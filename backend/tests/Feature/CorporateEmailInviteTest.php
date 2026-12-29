<?php

use App\Mail\CorporateInviteMail;
use App\Models\CorporateClient;
use App\Models\CorporateInvite;
use App\Models\User;
use Illuminate\Support\Facades\Mail;

function ciToken(): string
{
    $url = Mail::sent(CorporateInviteMail::class)->last()->url;

    return substr($url, strrpos($url, '/') + 1);
}

function ciCompany(array $extra = []): array
{
    return $extra + [
        'name' => 'Fleet LLC', 'legal_form' => 'შპს', 'identification_code' => '405123456',
        'legal_address' => 'Tbilisi 1', 'actual_address' => 'Tbilisi 2', 'bank_name' => 'TBC', 'bank_code' => 'TBCBGE22',
        'bank_account' => 'GE00TB0000000000000001', 'contact' => 'Nino', 'phone' => '555123456', 'vat_payer' => '1',
        'password' => 'fleetpass1', 'password_confirmation' => 'fleetpass1',
    ];
}

beforeEach(function () {
    $this->withoutVite();
    Mail::fake();
    config(['app.url' => 'https://autopass.ge']);
});

it('lets the admin invite a company by e-mail and the company registers itself as active', function () {
    $admin = makeUser('555960001', User::ROLE_ADMIN);
    $this->actingAs($admin)->get('/dashboard/corporate/invites')->assertOk();
    $this->actingAs($admin)->post('/dashboard/corporate/invites', ['email' => 'Boss@Fleet.ge', 'company_name' => 'Fleet'])
        ->assertRedirect('/dashboard/corporate/invites');

    Mail::assertSent(CorporateInviteMail::class, fn ($mail) => $mail->hasTo('boss@fleet.ge')
        && str_starts_with($mail->url, 'https://autopass.ge/partner/register/') && $mail->companyName === 'Fleet');
    $html = Mail::sent(CorporateInviteMail::class)->last()->render();
    expect($html)->toContain('რეგისტრაციის დაწყება')->toContain('image/png');

    $token = ciToken();
    expect(CorporateInvite::first()->token_hash)->toBe(hash('sha256', $token));
    $this->post('/partner/logout');
    auth()->logout();

    $this->get("/partner/register/{$token}")->assertOk()->assertSee('boss@fleet.ge')->assertSee('Fleet');
    // The address cannot be swapped by the form.
    $this->post("/partner/register/{$token}", ciCompany(['email' => 'evil@x.ge']))->assertRedirect('/partner');

    $client = CorporateClient::where('identification_code', '405123456')->firstOrFail();
    expect($client->email)->toBe('boss@fleet.ge')
        ->and((bool) $client->ban)->toBeFalse()
        ->and($client->username)->toBe('405123456')
        ->and((bool) $client->password_must_change)->toBeFalse()
        ->and(CorporateInvite::first()->status())->toBe(CorporateInvite::STATUS_USED)
        ->and(CorporateInvite::first()->corporate_client_id)->toBe($client->id);
    $this->get('/partner')->assertOk();

    // One use only.
    $this->get("/partner/register/{$token}")->assertStatus(410);
    $this->post("/partner/register/{$token}", ciCompany(['identification_code' => '405999999']))->assertStatus(410);
    expect(CorporateClient::count())->toBe(1);

    // The new password works on the normal sign-in.
    $this->post('/partner/logout');
    $this->post('/partner/login', ['username' => '405123456', 'password' => 'fleetpass1'])->assertRedirect('/partner');
});

it('refuses wrong, expired, cancelled and replaced links and validates the form', function () {
    $admin = makeUser('555960002', User::ROLE_ADMIN);
    $this->get('/partner/register/'.str_repeat('a', 48))->assertStatus(410);

    $this->actingAs($admin)->post('/dashboard/corporate/invites', ['email' => 'a@fleet.ge']);
    $first = ciToken();
    $this->actingAs($admin)->post('/dashboard/corporate/invites', ['email' => 'a@fleet.ge']);
    $second = ciToken();
    $this->get("/partner/register/{$first}")->assertStatus(410);
    $this->get("/partner/register/{$second}")->assertOk();

    $this->post("/partner/register/{$second}", ciCompany(['password_confirmation' => 'other', 'identification_code' => '12', 'legal_form' => 'Ltd']))
        ->assertSessionHasErrors(['password', 'identification_code', 'legal_form']);
    // The legal form is picked from a list.
    $this->get("/partner/register/{$second}")->assertSee('<select required name="legal_form"', false)->assertSee('შეზღუდული პასუხისმგებლობის საზოგადოება');

    $invite = CorporateInvite::query()->latest('id')->first();
    $this->actingAs($admin)->post("/dashboard/corporate/invites/{$invite->id}/cancel");
    $this->get("/partner/register/{$second}")->assertStatus(410);

    $this->actingAs($admin)->post("/dashboard/corporate/invites/{$invite->id}/resend");
    $third = ciToken();
    $this->get("/partner/register/{$third}")->assertOk();
    $this->travel(8)->days();
    $this->get("/partner/register/{$third}")->assertStatus(410);
    expect(CorporateClient::count())->toBe(0);
});

it('does not invite an address that already has a company and needs an admin', function () {
    CorporateClient::forceCreate(['name' => 'Old', 'email' => 'old@fleet.ge', 'username' => 'old', 'session_version' => 1]);
    $admin = makeUser('555960003', User::ROLE_ADMIN);
    $this->actingAs($admin)->post('/dashboard/corporate/invites', ['email' => 'OLD@fleet.ge'])->assertSessionHasErrors('email');
    Mail::assertNothingSent();

    auth()->logout();
    $this->post('/dashboard/corporate/invites', ['email' => 'new@fleet.ge'])->assertRedirect();
    Mail::assertNothingSent();
});

it('leaves no invite behind when the mail cannot be sent', function () {
    Mail::shouldReceive('to')->andThrow(new RuntimeException('smtp down'));
    $admin = makeUser('555960004', User::ROLE_ADMIN);
    $this->actingAs($admin)->post('/dashboard/corporate/invites', ['email' => 'x@fleet.ge'])->assertSessionHasErrors('email');
    expect(CorporateInvite::count())->toBe(0);
});

it('serves the panel files under /partner/assets, since autopass.ge sends only /partner to Laravel', function () {
    $css = $this->get('/partner/assets/css/umami-admin.css')->assertOk();
    expect($css->headers->get('Content-Type'))->toContain('text/css');
    expect($this->get('/partner/assets/brand/logo.svg')->assertOk()->headers->get('Content-Type'))->toContain('image/svg+xml');

    foreach (['index.php', '../.env', 'css/../../.env', 'brand/../index.php', 'storage/x.png', 'css/missing.css', 'build'] as $bad) {
        $this->get('/partner/assets/'.$bad)->assertNotFound();
    }

    $this->get('/partner/login')->assertOk()->assertSee('/partner/assets/css/umami-admin.css')->assertSee('/partner/assets/brand/logo.svg')
        ->assertDontSee('href="/css/', false);
});

it('keeps an older free-text legal form when the admin edits the company', function () {
    $admin = makeUser('555960005', User::ROLE_ADMIN);
    $corp = CorporateClient::forceCreate(['name' => 'Old Co', 'legal_form' => 'LLC', 'identification_code' => '405000111',
        'email' => 'oldco@fleet.ge', 'username' => '405000111', 'session_version' => 1]);
    $this->actingAs($admin)->get("/dashboard/corporate/{$corp->id}/edit")->assertOk()->assertSee('<option value="LLC" selected', false);

    $form = ciCompany(['identification_code' => '405000111', 'email' => 'oldco@fleet.ge', 'legal_form' => 'LLC']);
    $this->actingAs($admin)->post("/dashboard/corporate/{$corp->id}/save", $form)->assertSessionHasNoErrors();
    $this->actingAs($admin)->post("/dashboard/corporate/{$corp->id}/save", ['legal_form' => 'Corp'] + $form)->assertSessionHasErrors('legal_form');
    $this->actingAs($admin)->post('/dashboard/corporate/store', ['legal_form' => 'LLC', 'identification_code' => '405000222', 'email' => 'n@fleet.ge'] + $form)
        ->assertSessionHasErrors('legal_form');
});
