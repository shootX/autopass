<?php

use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Models\User;
use App\Services\Sms\MockSmsGateway;
use Illuminate\Support\Facades\Hash;
use Tymon\JWTAuth\Facades\JWTAuth;

/** Optional password sign-in next to the SMS code, 2026-12-26. */
beforeEach(function () {
    config(['security.fleet_only_login' => true]);
    app(MockSmsGateway::class)->reset();
});

/** A new request with another token: the JWT guard otherwise keeps the user of the previous one. */
function opReset(): void
{
    foreach (['tymon.jwt', 'tymon.jwt.auth'] as $id) {
        app()->forgetInstance($id);
    }
    JWTAuth::clearResolvedInstances();
    app('auth')->forgetGuards();
}

function opDriver(string $phone): void
{
    static $n = 500;
    $corp = CorporateClient::forceCreate([
        'name' => 'Fleet Co', 'api_token' => CorporateClient::makeToken(), 'username' => 'opcorp'.($n++),
        'password' => Hash::make('corppass1'), 'password_must_change' => false, 'session_version' => 1, 'ban' => false,
    ]);
    $car = new FleetCar(['corporate_client_id' => $corp->id, 'plate' => 'OP'.($n++).'CD', 'brand' => 'Toyota', 'model' => 'Camry']);
    $car->forceFill(['driver_phone' => $phone, 'status' => FleetCar::STATUS_INVITED])->save();
}

function opSignInByCode($test, string $phone): string
{
    $sent = $test->postJson('/api/auth/code', ['phone' => $phone])->assertOk();

    return (string) $test->postJson('/api/auth/verify', ['temp_code' => $sent->json('temp_code'), 'code' => app(MockSmsGateway::class)->latestCode()])
        ->assertOk()->json('access_token');
}

it('gives a driver who came in by SMS code no password until they set one', function () {
    opDriver('555 30 40 01');
    $token = opSignInByCode($this, '555 30 40 01');

    $this->withToken($token)->getJson('/api/me')->assertOk()->assertJsonPath('user.has_password', false);
    expect(User::query()->where('phone', '555 30 40 01')->first()->toArray())->not->toHaveKey('password_set_at');
    $this->postJson('/api/login', ['phone' => '555 30 40 01', 'password' => 'anything1'])->assertStatus(401);
});

it('lets a signed-in driver set a password with an SMS code, then sign in with it', function () {
    opDriver('555 30 40 02');
    $token = opSignInByCode($this, '555 30 40 02');

    $sent = $this->withToken($token)->postJson('/api/password/code')->assertOk();
    $code = app(MockSmsGateway::class)->latestCode();

    $this->withToken($token)->postJson('/api/password', ['temp_code' => $sent->json('temp_code'), 'code' => $code, 'password' => 'short'])
        ->assertStatus(422)->assertJsonPath('error', 'პაროლი მინიმუმ 8 სიმბოლო უნდა იყოს.');

    $fresh = $this->withToken($token)->postJson('/api/password', ['temp_code' => $sent->json('temp_code'), 'code' => $code, 'password' => 'myPassw0rd'])
        ->assertOk()->assertJsonPath('user.has_password', true)->json('access_token');
    expect($fresh)->not->toBeEmpty();

    // The old session is gone, the one handed back works.
    opReset();
    $this->withToken($token)->getJson('/api/me')->assertStatus(401);
    opReset();
    $this->withToken($fresh)->getJson('/api/me')->assertOk();

    opReset();
    $this->postJson('/api/login', ['phone' => '+995 555 30 40 02', 'password' => 'myPassw0rd'])
        ->assertOk()->assertJsonStructure(['access_token', 'user'])->assertJsonPath('user.has_password', true);
});

it('does not take a code sent to another account', function () {
    opDriver('555 30 40 03');
    opDriver('555 30 40 04');
    $mine = opSignInByCode($this, '555 30 40 03');
    opReset();
    $theirs = opSignInByCode($this, '555 30 40 04');
    opReset();

    $sent = $this->withToken($theirs)->postJson('/api/password/code')->assertOk();
    $code = app(MockSmsGateway::class)->latestCode();
    opReset();

    $this->withToken($mine)->postJson('/api/password', ['temp_code' => $sent->json('temp_code'), 'code' => $code, 'password' => 'myPassw0rd'])
        ->assertStatus(422);
});

it('counts a password an admin set and keeps refusing a password login that needs a reset', function () {
    opDriver('555 30 40 05');
    $user = User::forceCreate(['phone' => '555 30 40 05', 'password' => 'adminSet99', 'role' => User::ROLE_USER, 'phone_verified_at' => now(), 'ref_code' => 'OPX05']);
    expect($user->fresh()->has_password)->toBeTrue();
    $this->postJson('/api/login', ['phone' => '555 30 40 05', 'password' => 'adminSet99'])->assertOk();

    $user->forceFill(['password_reset_required' => true])->save();
    opReset();
    $this->postJson('/api/login', ['phone' => '555 30 40 05', 'password' => 'adminSet99'])
        ->assertStatus(403)->assertJsonPath('password_reset_required', true);

    // Signing in by SMS code no longer clears the reset: the password stays refused until a new one is set.
    opSignInByCode($this, '555 30 40 05');
    expect((bool) $user->fresh()->password_reset_required)->toBeTrue();
});

it('sends no password-reset SMS to a number outside every fleet', function () {
    User::forceCreate(['phone' => '555 30 40 06', 'password' => 'oldPassw0rd', 'role' => User::ROLE_USER, 'phone_verified_at' => now(), 'ref_code' => 'OPX06']);
    $this->postJson('/api/change_password', ['phone' => '555 30 40 06'])->assertOk();
    expect(app(MockSmsGateway::class)->messages)->toBe([]);
});
