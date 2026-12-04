<?php

use App\Models\CarBrand;
use App\Models\CarModel;
use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Models\Package;
use App\Models\PackagePrice;
use App\Models\TbcPayment;
use App\Models\UserCar;
use App\Models\UserPackage;
use App\Services\Payments\FlittCheckout;
use Illuminate\Support\Facades\Hash;

// Owner's rule 2026-12-04: a company car never buys a package; it gets only the one its company prepared.

/** A driver with a private sedan and a sedan that is in a company's fleet, and a sedan package of each kind. */
function companyCarFixture(): array
{
    $brand = CarBrand::query()->firstOrCreate(['name' => 'Toyota']);
    $model = CarModel::query()->forceCreate(['name' => 'Camry', 'type' => 'sedan', 'brand_id' => $brand->id]);
    $driver = makeUser('555 72 10 01');
    $own = UserCar::query()->create(['user_id' => $driver->id, 'model_id' => $model->id, 'plate' => 'PV100PV',
        'car_type' => 'sedan', 'body_status' => 'confirmed']);
    $company = UserCar::query()->create(['user_id' => $driver->id, 'model_id' => $model->id, 'plate' => 'CC100CC',
        'car_type' => 'sedan', 'body_status' => 'confirmed']);
    $corp = CorporateClient::forceCreate(['name' => 'Fleet Co', 'api_token' => CorporateClient::makeToken(), 'username' => 'fleetco9',
        'password' => Hash::make('corppass1'), 'password_must_change' => false, 'session_version' => 1]);
    $fleet = FleetCar::query()->forceCreate(['corporate_client_id' => $corp->id, 'plate' => 'CC100CC', 'brand' => 'Toyota', 'model' => 'Camry',
        'source' => 'api', 'year' => 2020, 'car_type' => 'sedan', 'body_status' => 'confirmed',
        'status' => FleetCar::STATUS_ACTIVE, 'user_id' => $driver->id, 'user_car_id' => $company->id]);

    $washes = Package::query()->create(['car_type' => 'sedan', 'count_washes' => 4]);
    PackagePrice::query()->create(['package_id' => $washes->id, 'month' => 1, 'price' => 40]);
    $discount = Package::query()->create(['car_type' => 'sedan', 'count_washes' => 0, 'type' => 'discount', 'full_price' => 30, 'percent' => 20]);
    PackagePrice::query()->create(['package_id' => $discount->id, 'month' => 1, 'price' => 25]);

    $checkout = Mockery::mock(FlittCheckout::class);
    $checkout->shouldReceive('checkoutUrl')->andReturn('https://checkout.example.test/company');
    app()->instance(FlittCheckout::class, $checkout);

    return compact('driver', 'own', 'company', 'fleet', 'washes', 'discount');
}

it('offers and sells packages for a private car only, never for a company car', function () {
    $f = companyCarFixture();
    $token = cwAs($f['driver']);

    $this->withToken($token)->getJson('/api/packages?discount=1&carid='.$f['own']->id)->assertOk()->assertJsonCount(2, 'packages');
    $this->withToken($token)->getJson('/api/packages?discount=1&carid='.$f['company']->id)->assertForbidden()
        ->assertJsonPath('error_code', 'company_car');

    foreach ([['package_id' => $f['washes']->id, 'sub_term' => 1], ['package_id' => $f['discount']->id], ['number_of_washes' => 4, 'sub_term' => 1]] as $pick) {
        $this->withToken($token)->postJson('/api/packages/buy', ['car_id' => $f['company']->id, 'renewal' => false] + $pick)
            ->assertForbidden()->assertJsonPath('error_code', 'company_car');
    }
    expect(TbcPayment::query()->where('payload->car_id', $f['company']->id)->exists())->toBeFalse();

    $this->withToken($token)->postJson('/api/packages/buy', ['car_id' => $f['own']->id, 'package_id' => $f['washes']->id, 'sub_term' => 1, 'renewal' => false])
        ->assertOk()->assertJsonPath('success', true);
});

it('refuses a company car even when its company or the car is blocked', function () {
    $f = companyCarFixture();
    $f['fleet']->forceFill(['status' => FleetCar::STATUS_BLOCKED])->save();
    $f['fleet']->client->forceFill(['ban' => 1])->save();

    $this->withToken(cwAs($f['driver']))->postJson('/api/packages/buy', ['car_id' => $f['company']->id, 'package_id' => $f['washes']->id, 'sub_term' => 1, 'renewal' => false])
        ->assertForbidden()->assertJsonPath('error_code', 'company_car');
});

it('does not let renewal be switched on for an older package of a company car', function () {
    config(['services.auto_renew' => true]);
    $f = companyCarFixture();
    $old = UserPackage::query()->create(['user_id' => $f['driver']->id, 'package_id' => $f['washes']->id, 'user_car_id' => $f['company']->id,
        'body_type' => 'sedan', 'start_date' => now()->subDay(), 'end_date' => now()->addDays(20), 'number_of_washes' => 4,
        'used_washes' => 0, 'rectoken' => 'tok', 'qr_code' => 'old-company-car-code']);

    $this->withToken(cwAs($f['driver']))->postJson("/api/packages/{$old->id}/renewal", ['renewal' => true])
        ->assertStatus(422)->assertJsonPath('code', 'company_car');
    // Still listed until it ends.
    $this->withToken(cwAs($f['driver']))->getJson('/api/packages/my')->assertOk()->assertJsonPath('packages.0.id', $old->id);
});
