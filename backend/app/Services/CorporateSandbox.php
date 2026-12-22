<?php

namespace App\Services;

use App\Models\CorporateClient;
use App\Models\CorporatePackage;
use App\Models\CorporateWashPool;
use App\Models\FleetCar;
use Closure;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

/**
 * A request with a company's test key. It runs the real code against a demo company made for that one request, all
 * inside a transaction that is always rolled back: the answers are real, nothing is saved, no SMS is sent and the
 * company's own cars are never read. So every request starts from the same demo fleet.
 */
class CorporateSandbox
{
    /** Stable, so an id read in one request works in the next; far above real ids. */
    public const PACKAGE_ID = 999000001;

    /** Not valid plates, so they never meet a real car. */
    private const CARS = [
        ['DEMO001', 'DEMO-1', FleetCar::STATUS_ACTIVE, 'Corolla', 'sedan', 'გიორგი', 'ბერიძე', '555 00 00 01'],
        ['DEMO002', 'DEMO-2', FleetCar::STATUS_INVITED, 'RAV4', 'suv', 'ნინო', 'კაპანაძე', '555 00 00 02'],
        ['DEMO003', 'DEMO-3', FleetCar::STATUS_BLOCKED, 'Corolla', 'sedan', 'დავით', 'გელაშვილი', '555 00 00 03'],
    ];

    /** @param  Closure(CorporateClient): Response  $request */
    public static function run(Closure $request): Response
    {
        $level = DB::transactionLevel();
        DB::beginTransaction();
        try {
            $response = $request(self::company());
        } finally {
            DB::rollBack($level);
        }
        $response->headers->set('X-Autopass-Sandbox', 'true');

        return $response;
    }

    private static function company(): CorporateClient
    {
        $client = CorporateClient::forceCreate(['name' => 'Autopass Sandbox', 'washes_balance' => 20, 'session_version' => 1,
            'password_must_change' => false]);
        $client->sandbox = true;
        foreach (['sedan', 'suv'] as $type) {
            CorporateWashPool::query()->forceCreate(['corporate_client_id' => $client->id, 'car_type' => $type, 'balance' => 10]);
        }
        $package = CorporatePackage::query()->forceCreate(['id' => self::PACKAGE_ID, 'corporate_client_id' => $client->id,
            'title' => 'Demo Premium', 'type' => CorporatePackage::TYPE_DISCOUNT, 'washes' => 0, 'is_active' => true]);
        $package->prices()->createMany([
            ['car_type' => 'sedan', 'full_price' => 30, 'percent' => 100],
            ['car_type' => 'suv', 'full_price' => 40, 'percent' => 100],
        ]);
        foreach (self::CARS as [$plate, $id, $status, $model, $type, $name, $surname, $phone]) {
            (new FleetCar)->forceFill(['corporate_client_id' => $client->id, 'plate' => $plate, 'external_id' => $id, 'status' => $status,
                'brand' => 'Toyota', 'model' => $model, 'year' => 2020, 'car_type' => $type, 'body_requested' => $type,
                'body_status' => CarBody::CONFIRMED, 'body_source' => CarBody::BY_CATALOG, 'driver_name' => $name, 'driver_surname' => $surname,
                'driver_phone' => $phone, 'source' => 'api', 'mode' => FleetCar::MODE_WASHES, 'washes_left' => 2])->save();
        }

        return $client;
    }
}
