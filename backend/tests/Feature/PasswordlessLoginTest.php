<?php

use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Models\FleetLoginLink;
use App\Models\User;
use App\Services\FleetInvites;
use App\Services\Security\RefreshTokens;
use App\Services\Sms\MockSmsGateway;
use Illuminate\Support\Facades\Hash;

/** Passwordless app sign-in, 2026-12-18: phone + SMS code, invite link, fleet drivers and staff only. */
beforeEach(function () {
    config(['security.fleet_only_login' => true]);
    app(MockSmsGateway::class)->reset();
});

function plCorp(bool $ban = false): CorporateClient
{
    return CorporateClient::forceCreate([
        'name' => 'Shota Chkhvirkia', 'api_token' => CorporateClient::makeToken(), 'username' => 'plcorp'.random_int(1, 99999),
        'password' => Hash::make('corppass1'), 'password_must_change' => false, 'session_version' => 1, 'ban' => $ban,
    ]);
}

function plCar(CorporateClient $corp, ?string $phone, string $status = FleetCar::STATUS_INVITED): FleetCar
{
    // A counter, not random_int: two random plates in one test sometimes matched and broke the unique plate index.
    static $plate = 100;
    $car = new FleetCar(['corporate_client_id' => $corp->id, 'plate' => 'AB'.($plate++).'CD', 'brand' => 'Toyota', 'model' => 'Camry']);
    $car->forceFill(['driver_phone' => $phone, 'status' => $status])->save();

    return $car;
}

function plSms(): MockSmsGateway
{
    return app(MockSmsGateway::class);
}

function plSignIn($test, string $phone)
{
    $sent = $test->postJson('/api/auth/code', ['phone' => $phone])->assertOk();

    return $test->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => plSms()->latestCode()]);
}

it('sends no code to a number no company added', function () {
    $this->postJson('/api/auth/code', ['phone' => '555 10 20 30'])
        ->assertStatus(403)->assertJsonPath('code', 'not_in_fleet');
    expect(plSms()->messages)->toBe([])
        ->and(User::query()->where('phone', '555 10 20 30')->exists())->toBeFalse();
});

it('signs in a fleet driver with a one-time code and makes the account', function () {
    plCar(plCorp(), '555 10 20 31');

    $sent = $this->postJson('/api/auth/code', ['phone' => '+995 555 10 20 31'])->assertOk();
    expect(plSms()->messages[0]['content'])->toContain('#'.plSms()->latestCode())->toContain('@');
    $code = plSms()->latestCode();

    $this->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => $code])
        ->assertOk()->assertJsonStructure(['access_token', 'user']);
    expect(User::query()->where('phone', '555 10 20 31')->value('phone_verified_at'))->not->toBeNull();

    // One-time: the same code does not work twice.
    $this->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => $code])->assertStatus(422);
});

it('refuses a wrong code and burns it after five tries', function () {
    plCar(plCorp(), '555 10 20 32');
    $sent = $this->postJson('/api/auth/code', ['phone' => '555102032'])->assertOk();
    $right = plSms()->latestCode();
    $wrong = $right === '000000' ? '111111' : '000000';
    for ($i = 0; $i < 5; $i++) {
        $this->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => $wrong])->assertStatus(422);
    }
    $this->travel(61)->seconds(); // past the per-minute request limit, still inside the code's 5 minutes
    $this->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => $right])->assertStatus(422);
});

it('keeps one SMS a minute per number', function () {
    plCar(plCorp(), '555 10 20 33');
    $this->postJson('/api/auth/code', ['phone' => '555102033'])->assertOk();
    $this->postJson('/api/auth/code', ['phone' => '555102033'])->assertStatus(422);
    expect(plSms()->messages)->toHaveCount(1);
});

it('keeps drivers of blocked cars and blocked companies out', function () {
    plCar(plCorp(), '555 10 20 34', FleetCar::STATUS_BLOCKED);
    $this->postJson('/api/auth/code', ['phone' => '555102034'])->assertStatus(403)->assertJsonPath('code', 'fleet_blocked');

    plCar(plCorp(ban: true), '555 10 20 35', FleetCar::STATUS_ACTIVE);
    $this->postJson('/api/auth/code', ['phone' => '555102035'])->assertStatus(403)->assertJsonPath('code', 'fleet_blocked');

    // One open car is enough.
    $corp = plCorp();
    plCar($corp, '555 10 20 36', FleetCar::STATUS_BLOCKED);
    plCar($corp, '555 10 20 36');
    $this->postJson('/api/auth/code', ['phone' => '555102036'])->assertOk();
});

it('lets car-wash managers in without a company car', function () {
    makeUser('555 10 20 37', User::ROLE_MANAGER);
    plSignIn($this, '555102037')->assertOk();
});

it('signs in once with the invite link, then the link is spent', function () {
    $car = plCar(plCorp(), null);
    expect(FleetInvites::setDriver($car, '555102038'))->toBe('sent');

    $sms = collect(plSms()->messages)->firstWhere('purpose', 'fleet_invite');
    expect($sms['content'])->toContain('Shota Chkhvirkia')->toMatch('#/i/[A-Za-z0-9_-]{22}$#');
    preg_match('#/i/([A-Za-z0-9_-]+)$#', $sms['content'], $m);

    $this->postJson('/api/auth/link', ['token' => $m[1]])->assertOk()->assertJsonStructure(['access_token']);
    expect(User::query()->where('phone', '555 10 20 38')->exists())->toBeTrue();
    $this->postJson('/api/auth/link', ['token' => $m[1]])->assertStatus(422)->assertJsonPath('code', 'link_invalid');
});

it('drops the link when the company resends, changes the driver or blocks the car, and when it expires', function () {
    $car = plCar(plCorp(), null);
    FleetInvites::setDriver($car, '555102039');
    preg_match('#/i/([A-Za-z0-9_-]+)$#', collect(plSms()->messages)->last()['content'], $first);

    // A new invite replaces the old link.
    $car->forceFill(['invited_at' => now()->subMinutes(5)])->save();
    FleetInvites::invite($car->fresh());
    preg_match('#/i/([A-Za-z0-9_-]+)$#', collect(plSms()->messages)->last()['content'], $second);
    $this->postJson('/api/auth/link', ['token' => $first[1]])->assertStatus(422);

    // Blocked car.
    FleetInvites::setBlocked($car->fresh(), true);
    $this->postJson('/api/auth/link', ['token' => $second[1]])->assertStatus(422);

    // Another driver.
    $other = plCar(plCorp(), null);
    FleetInvites::setDriver($other, '555102040');
    preg_match('#/i/([A-Za-z0-9_-]+)$#', collect(plSms()->messages)->last()['content'], $third);
    $other->forceFill(['driver_phone' => '555 10 20 41'])->save();
    $this->postJson('/api/auth/link', ['token' => $third[1]])->assertStatus(422);

    // Expired.
    $late = plCar(plCorp(), null);
    FleetInvites::setDriver($late, '555102042');
    preg_match('#/i/([A-Za-z0-9_-]+)$#', collect(plSms()->messages)->last()['content'], $fourth);
    FleetLoginLink::query()->where('fleet_car_id', $late->id)->update(['expires_at' => now()->subMinute()]);
    $this->postJson('/api/auth/link', ['token' => $fourth[1]])->assertStatus(422);

    expect(FleetLoginLink::query()->count())->toBeGreaterThan(0)
        ->and(FleetLoginLink::query()->pluck('token_hash')->contains($fourth[1]))->toBeFalse();
});

it('closes the old password sign-in and sign-up to numbers outside a fleet', function () {
    User::forceCreate(['phone' => '555 10 20 43', 'password' => Hash::make('secret12'), 'role' => User::ROLE_USER,
        'ref_code' => 'PLX43', 'phone_verified_at' => now()]);
    $this->postJson('/api/login', ['phone' => '555 10 20 43', 'password' => 'secret12'])
        ->assertStatus(403)->assertJsonPath('code', 'not_in_fleet');
    $this->postJson('/api/register', ['phone' => '555 10 20 44'])->assertStatus(403);

    plCar(plCorp(), '555 10 20 43');
    $this->postJson('/api/login', ['phone' => '555 10 20 43', 'password' => 'secret12'])->assertOk();
});

it('signs a driver out at the next refresh once the car is blocked', function () {
    $car = plCar(plCorp(), '555 10 20 45');
    $cookie = plSignIn($this, '555102045')->assertOk()->getCookie(RefreshTokens::COOKIE, false)->getValue();

    FleetInvites::setBlocked($car->fresh(), true);
    $this->withCredentials()->withUnencryptedCookie(RefreshTokens::COOKIE, $cookie)->postJson('/api/refresh')
        ->assertStatus(403)->assertJsonPath('code', 'fleet_blocked');
});

it('gives the store-review number its fixed code without an SMS', function () {
    config(['security.review_phone' => '555 10 20 46', 'security.review_code' => '246810']);
    plCar(plCorp(), '555 10 20 46');
    $sent = $this->postJson('/api/auth/code', ['phone' => '555102046'])->assertOk();
    expect(plSms()->messages)->toBe([]);
    $this->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => '246810'])->assertOk();
});
