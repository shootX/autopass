<?php

use App\Mail\ApiKeyCodeMail;
use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Services\Sms\MockSmsGateway;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;

/** @return array{0: CorporateClient, 1: string, 2: array} the company, its live key and its panel session */
function akCorp(?string $email = 'boss@example.com'): array
{
    $plain = CorporateClient::makeToken();
    $corp = CorporateClient::forceCreate(['name' => 'Key Co', 'email' => $email, 'api_token' => $plain, 'username' => 'keyco',
        'password' => Hash::make('corppass1'), 'password_must_change' => false, 'session_version' => 1]);

    return [$corp, $plain, ['corporate_client_id' => $corp->id, 'corporate_session_version' => 1]];
}

function akCode(): string
{
    return Mail::sent(ApiKeyCodeMail::class)->last()->code;
}

beforeEach(function () {
    Mail::fake();
    app(MockSmsGateway::class)->reset();
});

it('shows the same key every time, only after the code from the company e-mail', function () {
    [$corp, $plain, $session] = akCorp();
    $this->withSession($session)->get('/partner/api-keys')->assertOk()->assertDontSee($plain)->assertSee('bo•••@example.com');
    $this->withSession($session)->post('/partner/api-keys/reset')->assertSessionHasErrors('code');

    $this->post('/partner/api-keys/code')->assertSessionHasNoErrors();
    Mail::assertSent(ApiKeyCodeMail::class, fn ($mail) => $mail->hasTo('boss@example.com'));
    $code = akCode();
    $this->post('/partner/api-keys/open', ['code' => $code === '000000' ? '111111' : '000000'])->assertSessionHasErrors('code');
    $this->get('/partner/api-keys')->assertDontSee($plain);
    $this->post('/partner/api-keys/open', ['code' => $code])->assertSessionHasNoErrors();
    $page = $this->get('/partner/api-keys')->assertOk()->assertSee($plain)->assertSee('test_');
    expect($page->headers->get('Cache-Control'))->toContain('no-store');

    // The time runs out, and a used code opens nothing.
    $this->travel(6)->minutes();
    $this->get('/partner/api-keys')->assertDontSee($plain);
    $this->post('/partner/api-keys/open', ['code' => $code])->assertSessionHasErrors('code');

    $this->post('/partner/api-keys/code');
    $this->post('/partner/api-keys/open', ['code' => akCode()]);
    $this->get('/partner/api-keys')->assertSee($plain);
    $this->post('/partner/api-keys/reset')->assertSessionHasNoErrors();
    $this->get('/partner/api-keys')->assertDontSee($plain);
    $this->getJson('/api/corporate/vehicles', ['X-Api-Key' => $plain])->assertUnauthorized();
    $this->getJson('/api/corporate/vehicles', ['X-Api-Key' => $corp->fresh()->readableToken()])->assertOk();
});

it('stops guessing after five wrong codes and limits how often a code is sent', function () {
    [, , $session] = akCorp();
    $this->withSession($session)->post('/partner/api-keys/code')->assertSessionHasNoErrors();
    $this->post('/partner/api-keys/code')->assertSessionHasErrors('code');
    $code = akCode();
    foreach (range(1, 5) as $i) {
        $this->post('/partner/api-keys/open', ['code' => $code === '000000' ? '111111' : '000000'])->assertSessionHasErrors('code');
    }
    $this->post('/partner/api-keys/open', ['code' => $code])->assertSessionHasErrors('code');
    Mail::assertSentCount(1);
});

it('says so when there is no e-mail or the key is from before keys were readable', function () {
    [$corp, $plain, $session] = akCorp(null);
    $this->withSession($session)->get('/partner/api-keys')->assertOk()->assertSee(__('admin.api_no_email'));
    $this->post('/partner/api-keys/code')->assertSessionHasErrors('code');

    DB::table('corporate_clients')->where('id', $corp->id)->update(['email' => 'boss@example.com', 'api_token_encrypted' => null]);
    $this->post('/partner/api-keys/code');
    $this->post('/partner/api-keys/open', ['code' => akCode()]);
    $this->get('/partner/api-keys')->assertSee(__('admin.api_key_old', ['last4' => substr($plain, -4)]));
    $this->getJson('/api/corporate/vehicles', ['X-Api-Key' => $plain])->assertOk();
});

it('answers a test key from a demo fleet and saves nothing', function () {
    fakeYearCatalog();
    [$corp, $live] = akCorp();
    FleetCar::query()->create(['corporate_client_id' => $corp->id, 'plate' => 'RE111AL', 'brand' => 'Toyota', 'model' => 'Camry', 'source' => 'manual']);
    $key = ['X-Api-Key' => $corp->testToken()];
    $before = [CorporateClient::query()->count(), FleetCar::query()->count()];

    $this->getJson('/api/corporate/vehicles', $key)->assertOk()->assertHeader('X-Autopass-Sandbox', 'true')
        ->assertJsonCount(3, 'vehicles')->assertJsonPath('vehicles.0.plate', 'DEMO001')->assertJsonMissing(['plate' => 'RE111AL']);
    $package = $this->getJson('/api/corporate/discounts', $key)->assertOk()->json('discount_packages.0.id');
    $row = ['plate' => 'SA101SA', 'brand' => 'Toyota', 'model' => 'Avensis', 'year' => 2021, 'body_type' => 'suv', 'phone' => '555 12 34 56',
        'driver_name' => 'Gio', 'driver_surname' => 'Beridze', 'discount_package_id' => $package];
    // Twice the same: the first one was not kept.
    $this->postJson('/api/corporate/vehicles', $row, $key)->assertOk()->assertJsonPath('added', 1)->assertJsonPath('warnings', []);
    $this->postJson('/api/corporate/vehicles', $row, $key)->assertOk()->assertJsonPath('added', 1);
    $this->patchJson('/api/corporate/vehicles/id:DEMO-1', ['blocked' => true, 'phone' => '577 00 00 09', 'washes' => 3], $key)
        ->assertOk()->assertJsonPath('status', 'blocked')->assertJsonPath('washes', 3);
    $this->patchJson('/api/corporate/vehicles/DEMO001', ['washes' => 500], $key)->assertStatus(422)->assertJsonPath('error_code', 'washes_not_enough');
    $this->patchJson('/api/corporate/vehicles/RE111AL', ['blocked' => true], $key)->assertNotFound();

    expect([CorporateClient::query()->count(), FleetCar::query()->count()])->toBe($before)
        ->and(DB::transactionLevel())->toBeLessThanOrEqual(1)
        ->and(app(MockSmsGateway::class)->messages)->toHaveCount(0);

    // A blocked company has no sandbox either, and an unknown test key is no key.
    $corp->forceFill(['ban' => true])->save();
    $this->getJson('/api/corporate/vehicles', $key)->assertForbidden();
    $this->getJson('/api/corporate/vehicles', ['X-Api-Key' => 'test_nope'])->assertUnauthorized();
});
