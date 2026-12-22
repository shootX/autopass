<?php

namespace App\Services;

use App\Models\CorporateClient;
use App\Models\FleetCar;
use App\Support\Phone;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;

class FleetCars
{
    public static function plate(string $plate): string
    {
        return strtoupper(preg_replace('/[^A-Za-z0-9]/', '', $plate) ?? '');
    }

    public static function validPlate(string $plate): bool
    {
        return (bool) preg_match('/^[A-Z]{2}[0-9]{3}[A-Z]{2}$/', self::plate($plate));
    }

    /** A plate belongs to one fleet, whichever company has it. */
    public static function plateTaken(string $plate): bool
    {
        return FleetCar::query()
            ->whereRaw("upper(replace(replace(plate, ' ', ''), '-', '')) = ?", [self::plate($plate)])
            ->exists();
    }

    public static function formatPlate(string $plate): string
    {
        $plate = self::plate($plate);
        if (preg_match('/^([A-Z]{2})([0-9]{3})([A-Z]{2})$/', $plate, $parts)) {
            return $parts[1].' - '.$parts[2].' - '.$parts[3];
        }

        return $plate;
    }

    /**
     * Adds every row it can and lists the rows it skipped with the reason.
     *
     * @param  array<int, array<int, mixed>>  $rows
     * @return array{added: int, skipped: int, errors: list<array{row: int, plate: string, reason: string}>}
     */
    public static function importSheet(CorporateClient $client, array $rows, string $source): array
    {
        $added = 0;
        $pending = 0;
        $errors = [];
        $header = self::headerMap($rows[0] ?? []);
        $start = $header === null ? 0 : 1;

        for ($i = $start; $i < count($rows); $i++) {
            $row = $rows[$i];
            $car = [];
            foreach (self::COLUMNS as $index => $field) {
                $car[$field] = (string) ($row[$header === null ? $index : ($header[$field] ?? -1)] ?? '');
            }

            $result = self::add($client, $car, $source, $body);
            if ($result === 'added') {
                $added++;
                $pending += $body['status'] === CarBody::CONFIRMED ? 0 : 1;
            } elseif ($car['plate'] !== '' || $car['brand'] !== '' || $car['model'] !== '') {
                $errors[] = ['row' => $i + 1, 'plate' => self::plate($car['plate']), 'reason' => $result];
            }
        }

        return ['added' => $added, 'skipped' => count($errors), 'errors' => $errors, 'pending' => $pending];
    }

    /** Sheet columns in the order a sheet without a header row has them. */
    private const COLUMNS = ['plate', 'brand', 'model', 'year', 'body_type', 'phone', 'driver_name', 'driver_surname', 'insurance_contract', 'external_id'];

    /**
     * Adds a car and, when a driver phone is given, sends the driver the invite SMS. The brand and model are
     * found in the catalog. The company gives a body type as a hint: one complete catalog type confirms
     * automatically, but an ambiguous/incomplete list waits for the driver to pick. Unknown types are refused;
     * unavailable catalog data leaves the car unconfirmed. No QR or package allocation precedes confirmation.
     *
     * @param  array<string, mixed>  $row  plate, brand, model (or brand_id, model_id), year, body_type, phone,
     *                                     driver_name, driver_surname and, if known, insurance_contract, external_id
     * @param  array{status: string, types: list<string>}|null  $body
     * @return string 'added', 'duplicate', 'invalid', 'phone_invalid', 'phone_required' or a reason of FleetCarDetails
     */
    public static function add(CorporateClient $client, array $row, string $source, ?array &$body = null, ?FleetCar &$car = null): string
    {
        $body = ['status' => CarBody::UNKNOWN, 'types' => []];
        $plate = self::plate(FleetCarDetails::text($row, 'plate'));
        $phone = FleetCarDetails::text($row, 'phone');

        if (! self::validPlate($plate)) {
            return 'invalid';
        }
        if ($phone !== '' && Phone::normalize($phone) === null) {
            return 'phone_invalid';
        }
        $catalog = FleetCarDetails::catalog($row, $body);
        if (is_string($catalog)) {
            return $catalog;
        }
        if ($phone === '') {
            return 'phone_required';
        }
        $fields = FleetCarDetails::fields($client, $row + ['driver_name' => '', 'driver_surname' => '']);
        if (is_string($fields)) {
            return $fields;
        }
        if (self::plateTaken($plate)) {
            return 'duplicate';
        }

        try {
            $car = new FleetCar(['corporate_client_id' => $client->id, 'plate' => $plate, 'source' => $source] + $catalog);
            // In a savepoint, so a parallel add of the same plate doesn't end the caller's transaction on Postgres.
            DB::transaction(fn () => $car->forceFill($fields)->save());
        } catch (QueryException) {
            return 'duplicate';
        }

        $car->setRelation('client', $client);
        FleetInvites::setDriver($car, $phone, $fields);

        return 'added';
    }

    /**
     * A brand and model of the car catalog (geoapi.ge, or our own list while it is down), by id or by name.
     *
     * @return array{source: string, brand_id: int, model_id: int, brand: string, model: string}|null
     */
    public static function catalogModel(string $brandName, string $modelName, int $brandId = 0, int $modelId = 0): ?array
    {
        $catalog = app(CarCatalog::class);
        $same = fn (string $name) => fn (array $row) => mb_strtolower((string) $row['name']) === mb_strtolower($name);
        $brands = collect($catalog->brands());
        $brand = $brandId > 0 ? $brands->firstWhere('id', $brandId) : ($brandName === '' ? null : $brands->first($same($brandName)));
        if (! $brand) {
            return null;
        }
        $models = collect($catalog->models((int) $brand['id']) ?? []);
        $model = $modelId > 0 ? $models->firstWhere('id', $modelId) : ($modelName === '' ? null : $models->first($same($modelName)));
        if (! $model) {
            return null;
        }

        return [
            'source' => (string) ($model['source'] ?? $brand['source'] ?? CarCatalog::LOCAL),
            'brand_id' => (int) $brand['id'],
            'model_id' => (int) $model['id'],
            'brand' => (string) $brand['name'],
            'model' => (string) $model['name'],
        ];
    }

    /** What the panel says after a car is added: also when its body type still waits for confirmation. */
    public static function addedMessage(?array $body): string
    {
        return ($body['status'] ?? CarBody::CONFIRMED) === CarBody::CONFIRMED
            ? __('admin.fleet_car_added')
            : __('admin.fleet_car_added_pending');
    }

    /** Form errors for an add() result other than 'added'. */
    public static function addError(string $result): array
    {
        return match ($result) {
            'duplicate' => ['plate' => __('admin.fleet_plate_taken')],
            'phone_invalid', 'phone_required' => ['phone' => __('admin.fleet_phone_invalid')],
            'driver_name_required', 'driver_name_invalid' => ['driver_name' => __('admin.fleet_reason_'.$result)],
            'insurance_contract_invalid' => ['insurance_contract' => __('admin.fleet_reason_'.$result)],
            'external_id_invalid', 'external_id_taken' => ['external_id' => __('admin.fleet_reason_'.$result)],
            'unknown_model' => ['model_id' => __('admin.fleet_reason_unknown_model')],
            'year_invalid' => ['year' => __('admin.fleet_reason_year_invalid')],
            'body_type_required', 'body_type_invalid' => ['body_type' => __('admin.fleet_reason_'.$result)],
            'body_type_mismatch' => ['body_type' => __('admin.fleet_reason_body_type_mismatch')],
            default => ['plate' => __('admin.fleet_plate_format')],
        };
    }

    public static function templateCsv(): string
    {
        return "\xEF\xBB\xBFნომერი,მარკა,მოდელი,წელი,ძარა,ტელეფონი,სახელი,გვარი,დაზღვევის კონტრაქტი,შიდა ნომერი\nAB123CD,Toyota,Corolla,2018,sedan,555 12 34 56,გიორგი,ბერიძე,,\n";
    }

    /**
     * @param  array<int, mixed>  $row
     * @return array<string, int>|null the column of each field; null when the row is not a header
     */
    private static function headerMap(array $row): ?array
    {
        $aliases = [
            'plate' => ['plate', 'ნომერი', 'номер', 'number'],
            'brand' => ['brand', 'მარკა', 'ბრენდი', 'марка'],
            'model' => ['model', 'მოდელი', 'модель'],
            'year' => ['year', 'წელი', 'გამოშვების წელი', 'год', 'год выпуска'],
            'body_type' => ['body', 'body type', 'body_type', 'ძარა', 'ძარის ტიპი', 'кузов', 'тип кузова'],
            'phone' => ['phone', 'ტელეფონი', 'მძღოლის ტელეფონი', 'телефон'],
            'driver_name' => ['driver_name', 'name', 'სახელი', 'მძღოლის სახელი', 'имя'],
            'driver_surname' => ['driver_surname', 'surname', 'გვარი', 'მძღოლის გვარი', 'фамилия'],
            'insurance_contract' => ['insurance_contract', 'insurance', 'დაზღვევა', 'დაზღვევის კონტრაქტი', 'страховка'],
            'external_id' => ['external_id', 'id', 'შიდა ნომერი', 'внутренний номер'],
        ];
        $map = [];
        foreach ($row as $index => $cell) {
            $name = mb_strtolower(trim((string) $cell));
            foreach ($aliases as $field => $names) {
                if (in_array($name, $names, true)) {
                    $map[$field] = $index;
                }
            }
        }

        if (! isset($map['plate'], $map['brand'], $map['model'])) {
            return null;
        }

        return $map;
    }
}
