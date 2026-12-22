<?php

use App\Models\CorporateClient;
use App\Models\CorporatePackage;
use App\Models\FleetCar;
use App\Models\UserCar;
use App\Services\CorporateWashes;
use App\Services\FleetInvites;
use App\Services\Sms\MockSmsGateway;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;

/** Toyota Avensis of the faked catalog: SUV in 2021 (one type), sedan or wagon in 2016. */
function vdRow(array $extra = []): array
{
    return $extra + ['plate' => 'VD101VD', 'brand' => 'Toyota', 'model' => 'Avensis', 'year' => 2021, 'body_type' => 'suv',
        'phone' => '555 12 34 56', 'driver_name' => 'გიორგი', 'driver_surname' => 'ბერიძე'];
}

function vdCorp(string $username = 'vdco'): array
{
    $plain = CorporateClient::makeToken();
    $corp = CorporateClient::forceCreate(['name' => 'VD Co', 'api_token' => $plain, 'username' => $username,
        'password' => Hash::make('corppass1'), 'password_must_change' => false, 'session_version' => 1]);

    return [$corp, ['X-Api-Key' => $plain]];
}

function vdPackage(CorporateClient $corp, array $types = ['sedan', 'wagon', 'suv']): CorporatePackage
{
    $package = CorporatePackage::query()->forceCreate(['corporate_client_id' => $corp->id, 'title' => 'Premium', 'type' => 'discount', 'washes' => 0, 'is_active' => true]);
    $package->prices()->createMany(array_map(fn ($type) => ['car_type' => $type, 'full_price' => 30, 'percent' => 100], $types));

    return $package;
}

beforeEach(function () {
    app(MockSmsGateway::class)->reset();
});

it('needs the driver name and phone of a new car and keeps the optional details', function () {
    fakeYearCatalog();
    [$corp, $key] = vdCorp();

    $this->postJson('/api/corporate/vehicles', ['vehicles' => [
        vdRow(['driver_name' => '']),
        vdRow(['driver_surname' => 'B3']),
        vdRow(['phone' => '']),
        vdRow(['external_id' => 'car/1']),
        vdRow(['discount_package_id' => 999]),
        vdRow(['insurance_contract' => 'INS-77/2026', 'external_id' => 'CAR-0042']),
        vdRow(['plate' => 'VD102VD', 'phone' => '555 12 34 57', 'external_id' => 'CAR-0042']),
    ]], $key)->assertOk()->assertJsonPath('added', 1)
        ->assertJsonPath('skipped.*.reason', ['driver_name_required', 'driver_name_invalid', 'phone_required', 'external_id_invalid', 'package_unknown', 'external_id_taken']);

    foreach (['VD101VD', 'id:CAR-0042'] as $ref) {
        $this->getJson('/api/corporate/vehicles/'.$ref, $key)->assertOk()->assertJsonPath('vehicle.plate', 'VD101VD')
            ->assertJsonPath('vehicle.driver_name', 'გიორგი')->assertJsonPath('vehicle.driver_surname', 'ბერიძე')
            ->assertJsonPath('vehicle.insurance_contract', 'INS-77/2026')->assertJsonPath('vehicle.external_id', 'CAR-0042');
    }

    // Another company may use the same id for its own car and never reaches this one.
    [, $otherKey] = vdCorp('vdother');
    $this->getJson('/api/corporate/vehicles/id:CAR-0042', $otherKey)->assertNotFound();
    $this->patchJson('/api/corporate/vehicles/id:CAR-0042', ['plate' => 'VD109VD'], $otherKey)->assertNotFound();
    $this->postJson('/api/corporate/vehicles', vdRow(['plate' => 'VD103VD', 'external_id' => 'CAR-0042']), $otherKey)->assertOk()->assertJsonPath('added', 1);
});

it('gives a new car its package at once, or when its body type is confirmed', function () {
    fakeYearCatalog();
    [$corp, $key] = vdCorp();
    $package = vdPackage($corp);

    $this->postJson('/api/corporate/vehicles', ['vehicles' => [
        vdRow(['discount_package_id' => $package->id]),
        vdRow(['plate' => 'VD102VD', 'year' => 2016, 'body_type' => 'wagon', 'discount_package_id' => $package->id]),
        vdRow(['plate' => 'VD103VD', 'washes' => 3]),
    ]], $key)->assertOk()->assertJsonPath('added', 3)->assertJsonPath('warnings', [['plate' => 'VD103VD', 'reason' => 'washes_not_enough']]);

    $this->getJson('/api/corporate/vehicles/VD101VD', $key)->assertJsonPath('vehicle.mode', 'discount')->assertJsonPath('vehicle.discount_package_id', $package->id);
    $this->getJson('/api/corporate/vehicles/VD102VD', $key)->assertJsonPath('vehicle.mode', 'washes')
        ->assertJsonPath('vehicle.discount_package_id', null)->assertJsonPath('vehicle.pending_package_id', $package->id);

    $driver = makeUser('555 12 34 56');
    $this->withToken(cwAs($driver))->getJson('/api/me')->assertOk();
    $userCar = UserCar::query()->where('plate', 'VD102VD')->sole();
    $this->withToken(cwAs($driver))->postJson('/api/mycars/'.$userCar->id.'/body', ['car_type' => 'wagon'])->assertOk();
    expect(FleetCar::query()->where('plate', 'VD102VD')->sole()->only(['mode', 'corporate_package_id', 'pending_package_id', 'car_type']))
        ->toBe(['mode' => 'discount', 'corporate_package_id' => $package->id, 'pending_package_id' => null, 'car_type' => 'wagon']);
});

it('changes the plate of an active car in the driver app too and keeps its washes', function () {
    $f = cwFleet(10, 4);
    $key = ['X-Api-Key' => $f['corp']->api_token];
    makeUser('555 70 00 01');
    UserCar::query()->create(['user_id' => makeUser('555 70 00 02')->id, 'model_id' => $f['userCar']->model_id, 'plate' => 'ZZ111ZZ']);

    // Someone else's app car is never touched.
    $this->patchJson('/api/corporate/vehicles/AA123BB', ['plate' => 'ZZ111ZZ', 'external_id' => 'X1'], $key)
        ->assertStatus(422)->assertJsonPath('error_code', 'plate_taken');
    expect($f['car']->fresh()->external_id)->toBeNull();
    $this->patchJson('/api/corporate/vehicles/AA123BB', ['plate' => 'bad'], $key)->assertStatus(422)->assertJsonPath('error_code', 'invalid');

    $this->patchJson('/api/corporate/vehicles/AA123BB', ['plate' => 'ab-777-cd', 'external_id' => 'X1'], $key)->assertOk()
        ->assertJsonPath('plate', 'AB777CD')->assertJsonPath('washes', 4)->assertJsonPath('status', 'active');
    expect($f['userCar']->fresh()->plate)->toBe('AB777CD');
    $this->getJson('/api/corporate/vehicles/AA123BB', $key)->assertNotFound();
});

it('asks the driver again when an invited car gets the plate of their own car', function () {
    $f = cwFleet();
    $key = ['X-Api-Key' => $f['corp']->api_token];
    $f['car']->forceFill(['status' => 'invited', 'user_id' => null, 'user_car_id' => null, 'driver_consented_at' => now()])->save();
    $own = UserCar::query()->create(['user_id' => $f['driver']->id, 'model_id' => $f['userCar']->model_id, 'plate' => 'OW111OW', 'car_type' => 'sedan', 'body_status' => 'confirmed']);

    $this->patchJson('/api/corporate/vehicles/AA123BB', ['plate' => 'OW111OW'], $key)->assertOk();
    FleetInvites::activateFor($f['driver']);
    expect($f['car']->fresh()->only(['status', 'activation_error', 'user_car_id']))
        ->toBe(['status' => 'invited', 'activation_error' => 'driver_consent', 'user_car_id' => null])
        ->and($own->fresh()->user_id)->toBe($f['driver']->id);
});

it('moves a car to another model, returns washes of the old body type and refuses while a package runs', function () {
    fakeYearCatalog();
    $f = cwFleet(10, 4);
    $key = ['X-Api-Key' => $f['corp']->api_token];

    $change = ['model' => 'Avensis', 'year' => 2021, 'body_type' => 'suv'];
    $this->patchJson('/api/corporate/vehicles/AA123BB', ['model' => 'Avensis', 'year' => 2021], $key)->assertStatus(422)->assertJsonPath('error_code', 'body_type_required');
    // Refused as a whole: the SUV pool has no washes, so the model stays too.
    $this->patchJson('/api/corporate/vehicles/AA123BB', $change + ['washes' => 2], $key)->assertStatus(422)->assertJsonPath('error_code', 'washes_not_enough');
    expect($f['car']->fresh()->only(['model', 'washes_left']))->toBe(['model' => 'Camry', 'washes_left' => 4]);

    $this->patchJson('/api/corporate/vehicles/AA123BB', $change, $key)->assertOk()
        ->assertJsonPath('model', 'Avensis')->assertJsonPath('body_type', 'suv')->assertJsonPath('washes', 0);
    expect(CorporateWashes::balance($f['corp']->fresh())['types']['sedan']['free'])->toBe(10)
        ->and($f['userCar']->fresh()->only(['year', 'car_type']))->toBe(['year' => 2021, 'car_type' => 'suv'])
        ->and($f['userCar']->fresh()->model->name)->toBe('Avensis');

    userPackage($f['driver']->id, $f['userCar']->id);
    $this->patchJson('/api/corporate/vehicles/AA123BB', ['plate' => 'AB777CD'], $key)->assertStatus(422)->assertJsonPath('error_code', 'car_has_package');
});

it('changes nothing and sends no SMS when the company sends the same car again', function () {
    fakeYearCatalog();
    [$corp, $key] = vdCorp();
    $this->postJson('/api/corporate/vehicles', vdRow(['external_id' => 'A1']), $key)->assertOk();
    $before = FleetCar::query()->sole()->getAttributes();
    $this->travel(5)->minutes();
    Cache::flush();

    $this->patchJson('/api/corporate/vehicles/id:A1', vdRow(['external_id' => 'A1', 'brand' => 'TOYOTA']), $key)->assertOk()->assertJsonPath('invite', null);
    expect(array_diff_key(FleetCar::query()->sole()->getAttributes(), ['updated_at' => 1]))->toBe(array_diff_key($before, ['updated_at' => 1]))
        ->and(app(MockSmsGateway::class)->messages)->toHaveCount(1);
    $this->patchJson('/api/corporate/vehicles/id:A1', ['body_type' => 'sedan'], $key)->assertStatus(422)->assertJsonPath('error_code', 'body_type_confirmed');
});

it('keeps no name of a driver who was replaced or said no', function () {
    fakeYearCatalog();
    [$corp, $key] = vdCorp();
    $this->postJson('/api/corporate/vehicles', vdRow(), $key)->assertOk();

    $this->patchJson('/api/corporate/vehicles/VD101VD', ['phone' => '577 00 00 01', 'driver_name' => 'Nino'], $key)->assertStatus(422)->assertJsonPath('error_code', 'driver_name_required');
    $this->patchJson('/api/corporate/vehicles/VD101VD', ['phone' => '577 00 00 01'], $key)->assertOk()->assertJsonPath('driver_name', null);
    $this->patchJson('/api/corporate/vehicles/VD101VD', ['phone' => '577 00 00 02', 'driver_name' => 'Nino', 'driver_surname' => 'Kapanadze'], $key)
        ->assertOk()->assertJsonPath('driver_name', 'Nino')->assertJsonPath('driver_surname', 'Kapanadze');

    $driver = makeUser('577 00 00 02');
    $car = FleetCar::query()->sole();
    $car->forceFill(['activation_error' => FleetInvites::AWAITING_DRIVER])->save();
    expect(FleetInvites::decline($car, $driver))->toBeTrue()
        ->and($car->fresh()->only(['driver_name', 'driver_surname']))->toBe(['driver_name' => null, 'driver_surname' => null]);
});

it('edits the driver and insurance in the panel without a new SMS', function () {
    $f = cwFleet();
    $session = ['corporate_client_id' => $f['corp']->id, 'corporate_session_version' => 1];
    $url = '/partner/cars/'.$f['car']->id.'/driver';
    $data = ['phone' => $f['driver']->phone, 'driver_name' => 'Gio', 'driver_surname' => 'Beridze', 'insurance_contract' => 'INS-1'];

    $this->withSession($session)->post($url, $data)->assertSessionHasNoErrors()->assertSessionHas('message', __('admin.fleet_details_saved'));
    expect($f['car']->fresh()->only(['driver_name', 'insurance_contract', 'status']))->toBe(['driver_name' => 'Gio', 'insurance_contract' => 'INS-1', 'status' => 'active'])
        ->and(app(MockSmsGateway::class)->messages)->toHaveCount(0);
    $this->withSession($session)->get('/partner/fleet')->assertOk()->assertSee('Gio Beridze')->assertSee('INS-1');
    $this->withSession($session)->post($url, ['driver_name' => 'G10'] + $data)->assertSessionHasErrors('fleet');
});
