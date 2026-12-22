<?php

namespace App\Services;

use App\Models\BodyType;
use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Models\UserCar;
use Illuminate\Support\Facades\DB;

/**
 * What a company says about its car: the catalog car with its body type, the driver's name, the insurance contract
 * and the company's own id. Checks a new car's fields and changes a saved car without losing its washes or driver.
 */
class FleetCarDetails
{
    /** Text fields and what they may hold; a name is letters, an external id goes into a URL. */
    private const PATTERNS = [
        'driver_name' => "/^[\\p{L}\\p{M}][\\p{L}\\p{M} .'’-]{0,63}$/u",
        'driver_surname' => "/^[\\p{L}\\p{M}][\\p{L}\\p{M} .'’-]{0,63}$/u",
        'insurance_contract' => '/^[^\p{C}]{1,64}$/u',
        'external_id' => '/^[A-Za-z0-9._-]{1,64}$/',
    ];

    private const NAMES = ['driver_name', 'driver_surname'];

    /** App car columns that describe the old model's generation; a new model starts without them. */
    private const TRIM = ['generation_id' => null, 'generation_name' => null, 'modification_id' => null,
        'modification_name' => null, 'body_type' => null, 'photo' => null];

    public static function text(array $row, string $key): string
    {
        return isset($row[$key]) && is_scalar($row[$key]) ? trim((string) $row[$key]) : '';
    }

    /**
     * The catalog columns of a car, or why it can't be one. $body: the body status and the types to choose from.
     *
     * @param  array<string, mixed>  $row  brand, model (or brand_id, model_id), year, body_type
     * @param  array{status: string, types: list<string>}|null  $body
     * @return array<string, mixed>|'unknown_model'|'year_invalid'|'body_type_required'|'body_type_invalid'|'body_type_mismatch'
     */
    public static function catalog(array $row, ?array &$body = null): array|string
    {
        $body = ['status' => CarBody::UNKNOWN, 'types' => []];
        $model = FleetCars::catalogModel(self::text($row, 'brand'), self::text($row, 'model'),
            (int) self::text($row, 'brand_id'), (int) self::text($row, 'model_id'));
        if (! $model) {
            return 'unknown_model';
        }
        $year = self::text($row, 'year');
        $years = ctype_digit($year) ? app(CarCatalog::class)->modelYears($model['source'], $model['brand_id'], $model['model_id']) : null;
        if (! ctype_digit($year) || (int) $year < CarCatalog::MIN_YEAR || (int) $year > (int) now()->year + 1
            || ($years !== null && ! in_array((int) $year, $years, true))) {
            return 'year_invalid';
        }

        // The company always names the body type; geoapi.ge confirms it (below) and adds the generation.
        if (self::text($row, 'body_type') === '') {
            return 'body_type_required';
        }
        $type = BodyType::keyFor(self::text($row, 'body_type'));
        $known = array_keys(BodyType::options());
        if ($type === null || ! in_array($type, $known, true)) {
            $body['types'] = $known;

            return 'body_type_invalid';
        }
        $options = app(CarBody::class)->options($model['source'], $model['brand_id'], $model['model_id'], (int) $year);
        // When geoapi.ge names every body this model had that year, the company picks one of those.
        if ($options['types'] !== [] && ! $options['incomplete'] && ! in_array($type, $options['types'], true)) {
            $body['types'] = $options['types'];

            return 'body_type_mismatch';
        }
        // The type is confirmed only when geoapi.ge lists it. With no list, an incomplete one without this type,
        // or geoapi.ge down, the car is saved but waits: no washes until a re-check finds the type or an admin
        // confirms one. The company's type stays as the hint for both.
        $listed = in_array($type, $options['types'], true);
        // Several possible bodies belong to the driver's decision, even when the company named one.
        $confirmed = $listed && $options['status'] === CarBody::CONFIRMED;
        $status = $confirmed ? CarBody::CONFIRMED : ($options['types'] === [] ? CarBody::UNKNOWN : CarBody::CHOOSE);
        $generations = $confirmed ? ($options['generations'][$type] ?? []) : [];
        $body = ['status' => $status, 'types' => $options['types']];

        return [
            'brand' => mb_substr($model['brand'], 0, 64),
            'model' => mb_substr($model['model'], 0, 64),
            'year' => (int) $year,
            'catalog_source' => $model['source'],
            'catalog_brand_id' => $model['brand_id'],
            'catalog_model_id' => $model['model_id'],
            'car_type' => $confirmed ? $type : null,
            'body_status' => $status,
            'body_options' => $options['types'] === [] ? null : $options['types'],
            'body_incomplete' => $options['incomplete'],
            'body_source' => $confirmed ? CarBody::BY_CATALOG : null,
            'body_requested' => $type,
            // Not checked while geoapi.ge is down, so cars:check-bodies tries again.
            'body_checked_at' => $options['unavailable'] ? null : now(),
            'generation_id' => count($generations) === 1 ? $generations[0] : null,
        ];
    }

    /**
     * The driver's name, insurance contract and external id sent in $row, checked. Only sent fields come back; an
     * empty insurance contract or external id clears it, an empty name is refused.
     *
     * @return array<string, ?string>|'driver_name_required'|'driver_name_invalid'|'insurance_contract_invalid'|'external_id_invalid'|'external_id_taken'
     */
    public static function fields(CorporateClient $client, array $row, ?FleetCar $car = null): array|string
    {
        $fields = [];
        foreach (self::PATTERNS as $key => $pattern) {
            if (! array_key_exists($key, $row)) {
                continue;
            }
            $value = self::text($row, $key);
            $isName = in_array($key, self::NAMES, true);
            if ($value === '' && $isName) {
                return 'driver_name_required';
            }
            if (($value !== '' && ! preg_match($pattern, $value)) || is_array($row[$key])) {
                return $isName ? 'driver_name_invalid' : $key.'_invalid';
            }
            $fields[$key] = $value === '' ? null : $value;
        }
        if (isset($fields['external_id']) && $client->cars()->where('external_id', $fields['external_id'])
            ->when($car, fn ($query) => $query->whereKeyNot($car->id))->exists()) {
            return 'external_id_taken';
        }

        return $fields;
    }

    /**
     * Checks a change of a saved car and works out what to save, asking the catalog before any lock is taken.
     * Fields that repeat what is saved change nothing, so a company may send its whole car every time.
     *
     * @param  array<string, mixed>  $input
     * @return array{fields: array, plate: ?string, catalog: array, app: array}|string
     */
    public static function plan(FleetCar $car, array $input, ?array &$body = null): array|string
    {
        $body = ['status' => (string) $car->body_status, 'types' => $car->body_options ?? []];
        $fields = self::fields($car->client, $input, $car);
        if (is_string($fields)) {
            return $fields;
        }
        $fields = array_filter($fields, fn ($value, $key) => $car->{$key} !== $value, ARRAY_FILTER_USE_BOTH);
        $userCar = $car->user_car_id ? UserCar::query()->find($car->user_car_id) : null;

        $plate = null;
        if (array_key_exists('plate', $input) && FleetCars::plate(self::text($input, 'plate')) !== FleetCars::plate($car->plate)) {
            $plate = FleetCars::plate(self::text($input, 'plate'));
            if (! FleetCars::validPlate($plate)) {
                return 'invalid';
            }
            if (FleetCars::plateTaken($plate)) {
                return 'duplicate';
            }
            if ($userCar && UserCar::query()->where('plate', $plate)->whereKeyNot($userCar->id)->exists()) {
                return 'plate_taken';
            }
        }

        $catalog = self::changedCatalog($car, $input, $body);
        if (is_string($catalog)) {
            return $catalog;
        }
        if ($car->driver_consent_required && ($plate !== null || $catalog !== [] || array_intersect_key($fields, array_flip(self::NAMES)))) {
            return 'driver_consent';
        }
        // The driver's own running package was bought for this plate and body type.
        if ($userCar && ($plate !== null || $catalog !== []) && $userCar->holdsPackage()) {
            return 'car_has_package';
        }

        $app = [];
        if ($userCar && isset($catalog['catalog_model_id'])) {
            $copy = $car->replicate()->forceFill($catalog);
            $modelId = FleetInvites::modelId($copy);
            if ($modelId === null) {
                return 'unknown_model';
            }
            $app = ['model_id' => $modelId, 'year' => $catalog['year']] + $copy->bodyColumns() + FleetInvites::trim($copy) + self::TRIM;
        } elseif ($userCar && $catalog !== []) {
            $app = $catalog;
        }

        return ['fields' => $fields, 'plate' => $plate, 'catalog' => $catalog, 'app' => $app];
    }

    /** Saves a plan; call it inside the transaction of the whole request. */
    public static function apply(FleetCar $car, array $plan, string $actor): void
    {
        DB::transaction(function () use ($car, $plan, $actor) {
            CorporateClient::query()->whereKey($car->corporate_client_id)->lockForUpdate()->firstOrFail();
            $locked = FleetCar::query()->whereKey($car->id)->lockForUpdate()->firstOrFail();
            $columns = $plan['fields'] + $plan['catalog'];

            if (array_key_exists('car_type', $columns) && (int) $locked->washes_left > 0 && $locked->car_type !== $columns['car_type']) {
                if ($columns['car_type'] === null) {
                    // Still unconfirmed: the given washes stay counted in their own type's pool.
                    unset($columns['car_type']);
                } else {
                    // Another body type: the washes go back to the old type's pool.
                    CorporateWashes::allocate($locked, 0, $actor);
                }
            }
            if ($plan['catalog'] !== []) {
                $columns += ['qr_code' => null, 'qr_expires_at' => null];
            }
            if ($plan['plate'] !== null) {
                $columns += ['plate' => $plan['plate'], 'qr_code' => null, 'qr_expires_at' => null];
                if (! $locked->user_car_id) {
                    // The driver's yes was for the old plate; the new one is checked afresh when they sign in.
                    $columns += ['driver_consented_at' => null]
                        + ($locked->activation_error === FleetInvites::DECLINED ? [] : ['activation_error' => null]);
                }
                // The app car keeps its history and bookings under the new plate, also while it waits for the next driver.
                UserCar::withTrashed()->whereKey($locked->user_car_id ?? $locked->handover_user_car_id)
                    ->where('plate', $locked->plate)->update(['plate' => $plan['plate']]);
            }
            if ($plan['app'] !== [] && $locked->user_car_id) {
                UserCar::query()->find($locked->user_car_id)?->forceFill($plan['app'])->save();
            }
            $locked->forceFill($columns)->save();
            $car->setRawAttributes($locked->getAttributes(), true);
        });
    }

    /** The catalog columns a change brings; empty when it names the same car. */
    private static function changedCatalog(FleetCar $car, array $input, ?array &$body): array|string
    {
        $sent = array_intersect_key($input, array_flip(['brand', 'model', 'year', 'body_type']));
        if ($sent === []) {
            return [];
        }
        $same = fn (string $key) => ! array_key_exists($key, $sent)
            || mb_strtolower(self::text($sent, $key)) === mb_strtolower((string) $car->{$key});
        $sameModel = $same('brand') && $same('model');
        $type = array_key_exists('body_type', $sent) ? BodyType::keyFor(self::text($sent, 'body_type')) : null;
        $sameBody = ! array_key_exists('body_type', $sent)
            || ($type !== null && in_array($type, [$car->car_type, $car->body_requested], true));
        if ($sameModel && $same('year') && $sameBody) {
            return [];
        }
        if ($sameModel && $same('year') && $car->bodyConfirmed()) {
            // geoapi.ge, the driver or an admin confirmed this car's body; the company's input doesn't undo it.
            return 'body_type_confirmed';
        }

        $row = $sent + ['brand' => $car->brand, 'model' => $car->model, 'year' => $car->year];
        if ($sameModel) {
            $row += ['body_type' => $car->body_requested ?? $car->car_type];
        }
        $catalog = self::catalog($row, $body);
        if (is_array($catalog) && $sameModel && $car->year === null && $sameBody && $car->bodyConfirmed()) {
            // A car saved before years were kept: only its year was missing.
            $body = ['status' => CarBody::CONFIRMED, 'types' => []];

            return ['year' => $catalog['year']];
        }

        return $catalog;
    }

    /** A car as the company's API shows it. */
    public static function payload(FleetCar $car): array
    {
        return [
            'plate' => $car->plate,
            'external_id' => $car->external_id,
            'brand' => $car->brand,
            'model' => $car->model,
            'year' => $car->year ?? $car->userCar?->year,
            // null until confirmed; body_status choose: the driver picks one of body_types in the app.
            'body_type' => $car->carType(),
            'body_status' => $car->body_status,
            'body_types' => $car->body_options ?? [],
            'body_incomplete' => (bool) $car->body_incomplete,
            'status' => $car->status,
            'driver_name' => $car->driver_name,
            'driver_surname' => $car->driver_surname,
            'phone' => $car->driver_phone,
            'insurance_contract' => $car->insurance_contract,
            'mode' => $car->mode,
            'discount_package_id' => $car->corporate_package_id,
            // The package chosen while the body type was not confirmed; it starts once it is.
            'pending_package_id' => $car->pending_package_id,
            'washes' => (int) $car->washes_left,
        ];
    }
}
