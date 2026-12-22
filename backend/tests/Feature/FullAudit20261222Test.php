<?php

use App\Models\CarBrand;
use App\Models\CarModel;
use App\Models\CarWash;
use App\Models\CarWashService;
use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Models\Package;
use App\Models\PackageWash;
use App\Models\TbcPayment;
use App\Models\User;
use App\Models\UserCar;
use App\Models\UserPackage;
use App\Services\Points\ReferralReward;
use App\Support\AppSettings;
use Illuminate\Support\Facades\Hash;

/** Full audit 2026-12-22: fixes in the server. */
function fa22Wash(User $manager, string $start = '09:00', string $end = '20:00'): CarWash
{
    return CarWash::create(['name' => 'Audit branch '.random_int(1, 99999), 'address' => 'Addr', 'location' => '41.7,44.8',
        'manager_id' => $manager->id, 'work_time_start' => $start, 'work_time_end' => $end]);
}

function fa22Car(User $driver): UserCar
{
    $model = CarModel::create(['name' => 'Audit model', 'brand_id' => CarBrand::create(['name' => 'Audit brand'])->id, 'type' => 'sedan']);

    return UserCar::create(['car_type' => 'sedan', 'body_status' => 'confirmed', 'user_id' => $driver->id, 'model_id' => $model->id,
        'plate' => 'FA'.random_int(100, 999).'FA']);
}

it('lists branches without the manager e-mail or personal data', function () {
    $manager = makeUser('555950001', User::ROLE_MANAGER);
    $manager->forceFill(['email' => 'manager@example.com', 'name' => 'Nino'])->save();
    fa22Wash($manager);
    $token = auth('api')->login(makeUser('555950002'));

    $response = $this->withToken($token)->getJson('/api/branches')->assertOk();
    expect($response->json('branches.0'))->not->toHaveKey('manager')
        ->and($response->getContent())->not->toContain('manager@example.com')
        ->and($response->json('branches.0.phone'))->not->toBeNull();
});

it('counts a branch open past midnight as open at night', function () {
    $manager = makeUser('555950003', User::ROLE_MANAGER);
    $night = fa22Wash($manager, '08:00', '02:00');
    $day = fa22Wash($manager, '09:00', '20:00');
    $driver = makeUser('555950004');

    $this->travelTo(now()->setTime(1, 0));
    $ids = collect($this->withToken(auth('api')->login($driver))->getJson('/api/branches?open=1')->json('branches'))->pluck('id');
    expect($ids)->toContain($night->id)->not->toContain($day->id);

    $this->travelTo(now()->setTime(12, 0));
    $ids = collect($this->withToken(auth('api')->login($driver))->getJson('/api/branches?open=1')->json('branches'))->pluck('id');
    expect($ids)->toContain($night->id)->toContain($day->id);

    $this->travelTo(now()->setTime(5, 0));
    $ids = collect($this->withToken(auth('api')->login($driver))->getJson('/api/branches?open=1')->json('branches'))->pluck('id');
    expect($ids)->not->toContain($night->id)->not->toContain($day->id);
});

it('pays referral points in whole tetri, without float loss', function () {
    AppSettings::store(['point_price' => 0.1, 'referral_percent' => 6]);
    $inviter = makeUser('555950005');
    $friend = makeUser('555950006');
    $friend->forceFill(['referral_id' => $inviter->id])->save();
    $payment = TbcPayment::query()->create(['merchant_payment_id' => 'FA22REF', 'user_id' => $friend->id, 'type' => 'package',
        'amount' => 5, 'currency' => 'GEL', 'status' => 'succeeded', 'payload' => []]);

    // 5 GEL x 6% = 0.30 GEL = 3 points at 0.10 (float math gave 2.999... -> 2).
    expect(ReferralReward::forPayment($payment))->toBe(3);
});

it('refuses a booking more than 30 days ahead', function () {
    $manager = makeUser('555950007', User::ROLE_MANAGER);
    $wash = fa22Wash($manager);
    $service = CarWashService::forceCreate(['name' => 'Wash']);
    $wash->services()->attach($service->id);
    $driver = makeUser('555950008');
    $car = fa22Car($driver);
    $token = auth('api')->login($driver);

    $this->withToken($token)->postJson('/api/appointments/add', ['car_wash_id' => $wash->id, 'service_id' => $service->id,
        'car_id' => $car->id, 'date' => now()->addDays(45)->toDateString(), 'time' => '10:00'])
        ->assertStatus(422);
    $this->withToken($token)->postJson('/api/appointments/add', ['car_wash_id' => $wash->id, 'service_id' => $service->id,
        'car_id' => $car->id, 'date' => now()->addDays(10)->toDateString(), 'time' => '10:00'])
        ->assertOk();
});

it('signs a removed driver out on the next call, not after 24 hours', function () {
    config(['security.fleet_only_login' => true]);
    $corp = CorporateClient::forceCreate([
        'name' => 'Audit Co', 'api_token' => CorporateClient::makeToken(), 'username' => 'fa22corp'.random_int(1, 99999),
        'password' => Hash::make('corppass1'), 'password_must_change' => false, 'session_version' => 1, 'ban' => false,
    ]);
    $car = new FleetCar(['corporate_client_id' => $corp->id, 'plate' => 'FA111FA', 'brand' => 'Toyota', 'model' => 'Camry']);
    $driver = makeUser('555950009');
    $car->forceFill(['driver_phone' => '555950009', 'user_id' => $driver->id, 'status' => FleetCar::STATUS_ACTIVE])->save();
    $token = auth('api')->login($driver);

    $this->withToken($token)->getJson('/api/me')->assertOk();

    $car->forceFill(['status' => FleetCar::STATUS_BLOCKED])->save();
    cache()->forget('app-access:'.$driver->id);
    $this->withToken($token)->getJson('/api/me')->assertStatus(401)->assertJsonPath('code', 'fleet_blocked');

    // Staff are not fleet drivers: unaffected.
    $managerToken = auth('api')->login(makeUser('555950010', User::ROLE_MANAGER));
    $this->withToken($managerToken)->getJson('/api/me')->assertOk();
});

it('answers an API call without a token with JSON 401, not a redirect', function () {
    $response = $this->get('/api/me')->assertStatus(401);
    expect($response->headers->get('Content-Type'))->toContain('application/json');
});

it('sends the wash history with my packages', function () {
    $manager = makeUser('555950011', User::ROLE_MANAGER);
    $wash = fa22Wash($manager);
    $driver = makeUser('555950012');
    $car = fa22Car($driver);
    $package = Package::query()->create(['car_type' => 'sedan', 'count_washes' => 8]);
    $pass = UserPackage::query()->forceCreate(['user_id' => $driver->id, 'package_id' => $package->id, 'user_car_id' => $car->id,
        'start_date' => now()->subDays(3), 'end_date' => now()->addDays(27), 'number_of_washes' => 8, 'used_washes' => 1, 'qr_code' => 'FA22QR'.random_int(1000, 9999)]);
    PackageWash::query()->create(['user_package_id' => $pass->id, 'car_wash_id' => $wash->id, 'manager_id' => $manager->id]);
    $token = auth('api')->login($driver);

    $history = $this->withToken($token)->getJson('/api/packages/my')->assertOk()->json('packages.0.history');
    expect($history)->toHaveCount(1)
        ->and($history[0]['branch'])->toBe($wash->name)
        ->and($history[0]['at'])->not->toBeNull()
        ->and($history[0]['paid'])->toBeNull();
});
