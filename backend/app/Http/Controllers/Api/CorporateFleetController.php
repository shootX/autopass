<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\CorporateClient;
use App\Models\CorporatePackage;
use App\Models\FleetCar;
use App\Services\CarBody;
use App\Services\CarBodyStatus;
use App\Services\CorporateDiscounts;
use App\Services\CorporateWashes;
use App\Services\FleetCarDetails;
use App\Services\FleetCars;
use App\Services\FleetInvites;
use App\Support\Phone;
use Illuminate\Database\QueryException;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;

class CorporateFleetController extends Controller
{
    private const ADD_FIELDS = ['plate', 'brand', 'model', 'year', 'body_type', 'phone', 'driver_name', 'driver_surname',
        'insurance_contract', 'external_id', 'discount_package_id', 'washes'];

    public function index(Request $request)
    {
        $client = $this->client($request);
        if ($client instanceof JsonResponse) {
            return $client;
        }

        $cars = $client->cars()->with('userCar.model')->orderBy('plate')->get()
            ->map(fn (FleetCar $car) => FleetCarDetails::payload($car));

        return response()->json(['ok' => true, 'vehicles' => $cars]);
    }

    /** GET /vehicles/{ref}: one car, by plate or by the company's own id as id:CAR-0042. */
    public function show(Request $request, string $ref)
    {
        $client = $this->client($request);
        if ($client instanceof JsonResponse) {
            return $client;
        }
        $car = $this->car($client, $ref);

        return $car
            ? response()->json(['ok' => true, 'vehicle' => FleetCarDetails::payload($car)])
            : response()->json(['ok' => false, 'message' => 'Not found'], 404);
    }

    /** GET /balance: the company's washes, how many are given to cars and how many are free, in all and per body type. */
    public function balance(Request $request)
    {
        $client = $this->client($request);
        if ($client instanceof JsonResponse) {
            return $client;
        }

        return response()->json(['ok' => true] + CorporateWashes::balance($client));
    }

    /** GET /discounts: the company's active discount packages; PATCH a car with `discount_package_id` to use one. */
    public function discounts(Request $request)
    {
        $client = $this->client($request);
        if ($client instanceof JsonResponse) {
            return $client;
        }

        $packages = $client->discountPackages()->with('prices')->get()->map(fn ($package) => [
            'id' => (int) $package->id,
            'title' => $package->title,
            'monthly_limit' => $package->monthly_limit,
            'prices' => $package->prices->map(fn ($row) => CorporateDiscounts::payload($row))->values(),
        ]);

        return response()->json(['ok' => true, 'discount_packages' => $packages]);
    }

    /**
     * POST /vehicles: one car, or up to 500 in `vehicles`. A car may name its discount package or its share of the
     * washes at once; while its body type waits for confirmation the package waits with it.
     */
    public function store(Request $request)
    {
        $client = $this->client($request);
        if ($client instanceof JsonResponse) {
            return $client;
        }

        $payload = $request->input('vehicles');
        if (! is_array($payload)) {
            $payload = [$request->only(self::ADD_FIELDS)];
        }

        if (count($payload) > 500) {
            return response()->json(['ok' => false, 'message' => 'Too many vehicles'], 422);
        }

        $added = 0;
        $skipped = [];
        $pending = [];
        $warnings = [];
        foreach ($payload as $row) {
            if (! is_array($row)) {
                $skipped[] = ['plate' => '', 'reason' => 'invalid'];

                continue;
            }
            $plate = FleetCars::plate(FleetCarDetails::text($row, 'plate'));
            $packageId = FleetCarDetails::text($row, 'discount_package_id');
            $package = $packageId === '' ? null : CorporateDiscounts::find($client, (int) $packageId);
            $washes = FleetCarDetails::text($row, 'washes');
            if (($packageId !== '' && (! $package || $washes !== '')) || ($washes !== '' && ! ctype_digit($washes))) {
                // A car washes either at a discount package or from the company's washes.
                $skipped[] = ['plate' => $plate, 'reason' => $packageId !== '' && ! $package ? 'package_unknown' : 'washes_invalid'];

                continue;
            }

            $result = FleetCars::add($client, $row, 'api', $body, $car);
            if ($result !== 'added') {
                // A body type we don't know lists the ones we do, to send one of them as body_type.
                $skipped[] = ['plate' => $plate, 'reason' => $result]
                    + (in_array($result, ['body_type_invalid', 'body_type_mismatch'], true) ? ['body_types' => $body['types']] : []);

                continue;
            }
            $added++;
            if ($body['status'] !== CarBody::CONFIRMED) {
                // Added, but geoapi.ge did not list the type: no washes until it is confirmed.
                $pending[] = ['plate' => $plate, 'body_status' => $body['status'], 'body_types' => $body['types']];
            }
            if ($package && ! CorporateWashes::setMode($car, FleetCar::MODE_DISCOUNT, $package)) {
                $car->forceFill(['pending_package_id' => $package->id])->save();
            }
            if ($washes !== '' && ($given = CorporateWashes::allocate($car, (int) $washes, 'api')) !== 'ok') {
                // The car is added; only its washes were not given.
                $warnings[] = ['plate' => $plate, 'reason' => 'washes_'.$given];
            }
        }

        // pending: cars added whose body type geoapi.ge could not confirm yet (body_check re-asks it).
        return response()->json(['ok' => true, 'added' => $added, 'skipped' => $skipped, 'pending' => $pending, 'warnings' => $warnings]);
    }

    /**
     * PATCH /vehicles/{ref}: any of the car's fields (plate, brand, model, year, body_type, driver_name,
     * driver_surname, insurance_contract, external_id); {"phone": "5xx xx xx xx"} invites a new driver,
     * {"blocked": true|false} toggles the car, {"mode": "washes"|"discount"} picks how it washes, {"washes": 4}
     * sets its share of the pool, {"body_check": true} asks geoapi.ge again about a car whose body type it could
     * not tell. A refused request changes nothing.
     */
    public function update(Request $request, string $ref)
    {
        $client = $this->client($request);
        if ($client instanceof JsonResponse) {
            return $client;
        }

        $car = $this->car($client, $ref);
        if (! $car) {
            return response()->json(['ok' => false, 'message' => 'Not found'], 404);
        }
        $car->setRelation('client', $client);

        $validator = Validator::make($request->all(), [
            'phone' => ['sometimes', 'required', 'string', 'max:32'],
            'blocked' => ['sometimes', 'boolean'],
            'mode' => ['sometimes', 'string', Rule::in(FleetCar::MODES)],
            'discount_package_id' => ['sometimes', 'integer'],
            'washes' => ['sometimes', 'integer', 'min:0', 'max:100000'],
            'body_check' => ['sometimes', 'boolean'],
        ]);
        if ($validator->fails()) {
            return response()->json(['ok' => false, 'message' => $validator->errors()->first()], 422);
        }

        $phone = $request->has('phone') ? Phone::normalize(trim((string) $request->input('phone'))) : $car->driver_phone;
        if ($request->has('phone') && $phone === null) {
            return response()->json(['ok' => false, 'message' => 'Invalid phone', 'error_code' => 'phone_invalid'], 422);
        }
        $newDriver = $phone !== $car->driver_phone;
        if ($newDriver && $car->driver_consent_required) {
            return $this->refused('driver_consent');
        }
        $names = array_filter(['driver_name' => FleetCarDetails::text($request->all(), 'driver_name'),
            'driver_surname' => FleetCarDetails::text($request->all(), 'driver_surname')]);
        if ($newDriver && count($names) === 1) {
            return $this->refused('driver_name_required');
        }
        $package = null;
        if ($request->has('discount_package_id')) {
            $package = CorporateDiscounts::find($client, $request->integer('discount_package_id'));
            if (! $package || $request->input('mode', FleetCar::MODE_DISCOUNT) !== FleetCar::MODE_DISCOUNT) {
                return response()->json(['ok' => false, 'message' => 'Unknown discount package', 'error_code' => 'package_unknown'], 422);
            }
        }
        $plan = FleetCarDetails::plan($car, $request->all(), $body);
        if (is_string($plan)) {
            return $this->refused($plan, $body['types'] ?? []);
        }
        if ($newDriver) {
            // The new driver's name is saved together with their phone.
            $plan['fields'] = array_diff_key($plan['fields'], ['driver_name' => true, 'driver_surname' => true]);
        }

        try {
            // A refusal inside throws its answer, so everything saved before it is rolled back.
            DB::transaction(fn () => $this->change($request, $client, $car, $plan, $package));
        } catch (QueryException $e) {
            Log::warning('corporate_vehicle_update_failed', ['car' => $car->id, 'exception' => $e::class]);

            // A parallel request took the plate or the external id.
            return response()->json(['ok' => false, 'message' => 'Conflict, try again', 'error_code' => 'conflict'], 409);
        }

        if ($request->boolean('body_check')) {
            // Asks geoapi.ge again about a car it could not tell.
            app(CarBodyStatus::class)->recheck($car, 'api');
        }
        // The same phone sent again is no new driver and no new SMS: a company may send its whole car every time.
        $invite = $newDriver ? FleetInvites::setDriver($car, $phone, $names) : null;
        if ($request->has('blocked')) {
            FleetInvites::setBlocked($car, $request->boolean('blocked'));
        }

        return response()->json(['ok' => true, 'invite' => $invite] + FleetCarDetails::payload($car->fresh('userCar')));
    }

    /** The part of a PATCH that is saved whole or not at all. */
    private function change(Request $request, CorporateClient $client, FleetCar $car, array $plan, ?CorporatePackage $package): void
    {
        FleetCarDetails::apply($car, $plan, 'api');

        // A discount package puts the car in discount mode at that package.
        if (($package || $request->input('mode') === FleetCar::MODE_DISCOUNT) && ! $car->bodyConfirmed()) {
            throw new HttpResponseException(response()->json(['ok' => false, 'message' => __('corporate.reason_body_unconfirmed'),
                'error_code' => 'body_unconfirmed', 'body_status' => $car->body_status], 422));
        }
        $allocated = $request->has('washes') ? CorporateWashes::allocate($car, $request->integer('washes'), 'api') : 'ok';
        if ($allocated === 'not_enough') {
            // Free washes of the car's own body type, the only ones it can get.
            $type = $car->carType();
            throw new HttpResponseException(response()->json(['ok' => false, 'message' => 'Not enough free washes of this body type',
                'error_code' => 'washes_not_enough', 'body_type' => $type,
                'free' => CorporateWashes::balance($client)['types'][$type]['free'] ?? 0], 422));
        }
        if ($allocated === 'no_body_type') {
            throw new HttpResponseException(response()->json(['ok' => false, 'message' => 'The car\'s body type is not confirmed yet',
                'error_code' => 'body_unconfirmed', 'body_status' => $car->body_status], 422));
        }
        if ($request->has('mode') || $package) {
            CorporateWashes::setMode($car, (string) $request->input('mode', FleetCar::MODE_DISCOUNT), $package);
        }
    }

    public function destroy(Request $request, string $ref)
    {
        $client = $this->client($request);
        if ($client instanceof JsonResponse) {
            return $client;
        }

        $car = $this->car($client, $ref);
        if (! $car) {
            return response()->json(['ok' => false, 'message' => 'Not found'], 404);
        }

        CorporateWashes::deleteCar($car, 'api');

        return response()->json(['ok' => true]);
    }

    /** @param  list<string>  $types  the body types to choose from, when that is what is wrong */
    private function refused(string $reason, array $types = []): JsonResponse
    {
        return response()->json(['ok' => false, 'message' => __('admin.fleet_reason_'.$reason), 'error_code' => $reason]
            + (in_array($reason, ['body_type_invalid', 'body_type_mismatch'], true) ? ['body_types' => $types] : []), 422);
    }

    /** The company's car by plate, or by its own id written as id:CAR-0042. */
    private function car(CorporateClient $client, string $ref): ?FleetCar
    {
        return str_starts_with($ref, 'id:')
            ? $client->cars()->where('external_id', substr($ref, 3))->first()
            : $client->cars()->where('plate', FleetCars::plate($ref))->first();
    }

    private function client(Request $request): CorporateClient|JsonResponse
    {
        $key = $request->bearerToken() ?: $request->header('X-Api-Key');
        if (! $key) {
            return response()->json(['ok' => false, 'message' => 'Unauthorized'], 401);
        }

        $client = CorporateClient::findByToken((string) $key);
        if (! $client) {
            return response()->json(['ok' => false, 'message' => 'Unauthorized'], 401);
        }

        if (! $client->api_token_used_at || $client->api_token_used_at->lt(now()->subMinutes(5))) {
            $client->forceFill(['api_token_used_at' => now()])->saveQuietly();
        }

        if ($client->ban) {
            return response()->json(['ok' => false, 'message' => 'Account is blocked'], 403);
        }

        if ($client->password_must_change) {
            return response()->json(['ok' => false, 'message' => 'Password change required'], 403);
        }

        return $client;
    }
}
