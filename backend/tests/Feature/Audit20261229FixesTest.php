<?php

use App\Http\Middleware\TrustConfiguredProxies;
use App\Mail\CorporateInviteMail;
use App\Mail\SiteLeadMail;
use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Models\SiteLead;
use App\Models\User;
use App\Services\Security\RefreshTokens;
use App\Services\Sms\MockSmsGateway;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;

/** Fixes of the full code audit 2026-12-29. */
beforeEach(function () {
    config(['security.fleet_only_login' => true]);
    app(MockSmsGateway::class)->reset();
});

function a29Car(string $phone, ?int $userId = null): FleetCar
{
    static $n = 100;
    $corp = CorporateClient::forceCreate([
        'name' => 'Fleet Co', 'api_token' => CorporateClient::makeToken(), 'username' => 'a29corp'.($n++),
        'password' => Hash::make('corppass1'), 'password_must_change' => false, 'session_version' => 1, 'ban' => false,
    ]);
    $car = new FleetCar(['corporate_client_id' => $corp->id, 'plate' => 'AZ'.($n++).'CD', 'brand' => 'Toyota', 'model' => 'Camry']);
    $car->forceFill(['driver_phone' => $phone, 'status' => $userId ? FleetCar::STATUS_ACTIVE : FleetCar::STATUS_INVITED, 'user_id' => $userId])->save();

    return $car;
}

it('sees the visitor behind Cloudflare, and only behind Cloudflare', function () {
    $cf = Request::create('/api/ref/ip', 'GET', server: ['REMOTE_ADDR' => '172.71.28.163', 'HTTP_CF_CONNECTING_IP' => '31.146.10.20']);
    TrustConfiguredProxies::useCloudflareClient($cf);
    expect($cf->ip())->toBe('31.146.10.20');

    // A direct call with a made-up header keeps its own address.
    $direct = Request::create('/api/ref/ip', 'GET', server: ['REMOTE_ADDR' => '203.0.113.9', 'HTTP_CF_CONNECTING_IP' => '1.2.3.4']);
    TrustConfiguredProxies::useCloudflareClient($direct);
    expect($direct->ip())->toBe('203.0.113.9');

    $junk = Request::create('/', 'GET', server: ['REMOTE_ADDR' => '172.71.28.163', 'HTTP_CF_CONNECTING_IP' => 'not-an-ip']);
    TrustConfiguredProxies::useCloudflareClient($junk);
    expect($junk->ip())->toBe('172.71.28.163');

    // Through the whole stack.
    $this->withServerVariables(['REMOTE_ADDR' => '162.158.1.1'])->withHeader('CF-Connecting-IP', '31.146.10.21')
        ->getJson('/api/ref/ip')->assertOk()->assertJsonPath('ip', '31.146.10.21');

    config(['security.cloudflare_client_ip' => false]);
    $off = Request::create('/', 'GET', server: ['REMOTE_ADDR' => '172.71.28.163', 'HTTP_CF_CONNECTING_IP' => '31.146.10.20']);
    TrustConfiguredProxies::useCloudflareClient($off);
    expect($off->ip())->toBe('172.71.28.163');
});

it('keeps an SMS-code session alive for an account whose old password needs a reset', function () {
    a29Car('555 29 00 01');
    $user = User::forceCreate(['phone' => '555 29 00 01', 'password' => 'adminSet99', 'role' => User::ROLE_USER, 'phone_verified_at' => now(), 'ref_code' => 'A2901']);
    $user->forceFill(['password_reset_required' => true])->save();

    $sent = $this->postJson('/api/auth/code', ['phone' => '555 29 00 01'])->assertOk();
    $res = $this->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => app(MockSmsGateway::class)->latestCode()])->assertOk();
    $cookie = collect($res->headers->getCookies())->first(fn ($c) => $c->getName() === RefreshTokens::COOKIE)->getValue();

    $this->withCredentials()->withUnencryptedCookie(RefreshTokens::COOKIE, $cookie)->postJson('/api/refresh')->assertOk()->assertJsonStructure(['access_token']);
    // The old password stays refused until a new one is set.
    $this->postJson('/api/login', ['phone' => '555 29 00 01', 'password' => 'adminSet99'])->assertStatus(403);
});

it('lets an admin-set password sign in and moves the company car to a phone the admin changed', function () {
    $admin = makeUser('555290100', User::ROLE_ADMIN);
    $driver = User::forceCreate(['phone' => '555 29 01 02', 'password' => 'oldPass99', 'role' => User::ROLE_USER,
        'phone_verified_at' => now(), 'ref_code' => 'A2902']);
    $driver->forceFill(['password_reset_required' => true])->save();
    $car = a29Car('555 29 01 02', $driver->id);

    // No name, e-mail, sex or birth date: a driver who came in by SMS has none.
    $this->actingAs($admin)->post("/dashboard/clients/{$driver->id}/edit_save", [
        'phone' => '555 29 01 03', 'password' => 'newPass1234',
    ])->assertRedirect(route('admin.clients.edit', $driver));

    $driver->refresh();
    expect($driver->phone)->toBe('555 29 01 03')
        ->and((bool) $driver->password_reset_required)->toBeFalse()
        ->and($driver->date_of_birth)->toBeNull()
        ->and($car->fresh()->driver_phone)->toBe('555 29 01 03');

    auth()->forgetGuards();
    $this->postJson('/api/login', ['phone' => '555 29 01 03', 'password' => 'newPass1234'])->assertOk();
});

it('shows an empty birth date for a driver who has none instead of today', function () {
    $admin = makeUser('555290200', User::ROLE_ADMIN);
    $driver = User::forceCreate(['phone' => '555 29 02 01', 'password' => 'x', 'role' => User::ROLE_USER, 'phone_verified_at' => now(), 'ref_code' => 'A2903']);
    $html = $this->actingAs($admin)->get("/dashboard/clients/{$driver->id}/edit")->assertOk()->getContent();
    expect($html)->toContain('name="date_of_birth" value=""')->not->toContain(now()->format('Y-m-d').'"');
});

it('e-mails a site request to the admins and still saves it when mail fails', function () {
    Mail::fake();
    makeUser('555290300', User::ROLE_ADMIN)->forceFill(['email' => 'boss@autopass.ge'])->save();
    $this->postJson('/api/site/lead', ['company' => 'Fleet LLC', 'phone' => '555 12 34 56'])->assertOk();
    Mail::assertQueued(SiteLeadMail::class, fn ($mail) => $mail->hasTo('boss@autopass.ge') && $mail->lead->company === 'Fleet LLC'
        && str_starts_with($mail->adminUrl, 'https://admin.autopass.ge/'));

    config(['services.leads.email' => 'sales@autopass.ge, bad-address']);
    $this->postJson('/api/site/lead', ['company' => 'Other', 'phone' => '555 12 34 57'])->assertOk();
    Mail::assertQueued(SiteLeadMail::class, fn ($mail) => $mail->hasTo('sales@autopass.ge') && ! $mail->hasTo('boss@autopass.ge'));

    $lead = SiteLead::query()->latest('id')->first();
    expect((new SiteLeadMail($lead, 'https://admin.autopass.ge/x'))->render())->toContain('Other')->toContain('#133A6B');
});

it('answers 422, not 500, when a field comes as a list', function () {
    $this->postJson('/api/auth/code', ['phone' => ['x']])->assertStatus(422);
    $this->postJson('/api/auth/link', ['token' => [1]])->assertStatus(422);
});

it('answers the fleet-only refusal in the app language', function () {
    $this->withHeader('X-App-Lang', 'en')->postJson('/api/auth/code', ['phone' => '555 29 09 09'])
        ->assertStatus(403)->assertJsonPath('error', 'No company has added this number. Please contact your company.');
});

it('refuses an invite registration whose identification code is already another company login', function () {
    $this->withoutVite();
    Mail::fake();
    config(['app.url' => 'https://autopass.ge']);
    $admin = makeUser('555290400', User::ROLE_ADMIN);
    $this->actingAs($admin)->post('/dashboard/corporate/invites', ['email' => 'new@fleet.ge', 'company_name' => 'Fleet']);
    $url = Mail::sent(CorporateInviteMail::class)->last()->url;
    $token = substr($url, strrpos($url, '/') + 1);
    CorporateClient::forceCreate(['name' => 'Old', 'username' => '405999888', 'api_token' => CorporateClient::makeToken(),
        'password' => Hash::make('x12345678'), 'session_version' => 1, 'ban' => false, 'password_must_change' => false]);
    auth()->logout();

    $this->from("/partner/register/{$token}")->post("/partner/register/{$token}", [
        'name' => 'Fleet LLC', 'legal_form' => 'შპს', 'identification_code' => '405999888',
        'legal_address' => 'Tbilisi 1', 'actual_address' => 'Tbilisi 2', 'bank_name' => 'TBC', 'bank_code' => 'TBCBGE22',
        'bank_account' => 'GE00TB0000000000000001', 'contact' => 'Nino', 'phone' => '555123456', 'vat_payer' => '1',
        'password' => 'fleetpass1', 'password_confirmation' => 'fleetpass1',
    ])->assertRedirect("/partner/register/{$token}")->assertSessionHasErrors('identification_code');
    expect(CorporateClient::query()->where('email', 'new@fleet.ge')->exists())->toBeFalse();
});

it('sends browser protection headers on the server pages', function () {
    $this->withoutVite();
    $this->get('/login')->assertOk()
        ->assertHeader('X-Frame-Options', 'SAMEORIGIN')
        ->assertHeader('X-Content-Type-Options', 'nosniff')
        ->assertHeader('Content-Security-Policy', "frame-ancestors 'self'; object-src 'none'; base-uri 'self'");
});

it('keeps the admin on a manager\'s form after saving and names the manager, not a client', function () {
    $admin = makeUser('555290200', User::ROLE_ADMIN);
    $manager = User::forceCreate(['phone' => '555 29 02 01', 'password' => 'oldPass99', 'role' => User::ROLE_MANAGER,
        'phone_verified_at' => now(), 'ref_code' => 'A2903']);

    $this->actingAs($admin)->post("/dashboard/clients/{$manager->id}/edit_save", [
        'name' => 'Nika', 'phone' => '555 29 02 01',
    ])->assertRedirect(route('admin.clients.edit', $manager))
        ->assertSessionHas('message', __('admin.manager_updated'));

    $this->actingAs($admin)->get(route('admin.clients.edit', $manager))
        ->assertSee(__('admin.edit_manager'))
        ->assertDontSee(__('admin.edit_client'));
});
