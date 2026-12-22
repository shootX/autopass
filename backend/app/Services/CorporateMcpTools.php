<?php

namespace App\Services;

use App\Http\Controllers\Api\CorporateFleetController;
use App\Models\BodyType;
use App\Models\CorporateClient;
use App\Models\FleetCar;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * What a company's AI assistant may do over MCP: read the fleet, add and change cars, pick packages, block and
 * unblock. Deleting a car is not offered on purpose (owner's rule, 2026-12-22). Every tool goes through the same
 * code as the REST API, so the checks are the same.
 */
class CorporateMcpTools
{
    /** @return list<array<string, mixed>> */
    public static function definitions(): array
    {
        $ref = ['ref' => ['type' => 'string', 'description' => 'The car: its plate (AB123CD), or your own id written as id:CAR-0042.']];
        $car = [
            'plate' => ['type' => 'string', 'description' => 'Georgian plate, two letters, three digits, two letters: AB123CD.'],
            'brand' => ['type' => 'string', 'description' => 'Brand as in the car catalog, for example Toyota.'],
            'model' => ['type' => 'string', 'description' => 'Model as in the car catalog, for example Corolla.'],
            'year' => ['type' => 'integer', 'description' => 'Production year.'],
            'body_type' => ['type' => 'string', 'enum' => array_keys(BodyType::options()), 'description' => 'Body type.'],
            'driver_name' => ['type' => 'string', 'description' => 'Driver\'s first name.'],
            'driver_surname' => ['type' => 'string', 'description' => 'Driver\'s surname.'],
            'phone' => ['type' => 'string', 'description' => 'Driver\'s Georgian mobile number, for example 555 12 34 56. A new number is a new driver: they get an invite SMS and the previous driver loses the car.'],
            'insurance_contract' => ['type' => 'string', 'description' => 'Insurance contract number, optional.'],
            'external_id' => ['type' => 'string', 'description' => 'The car\'s id in your own system, optional: Latin letters, digits, dot, dash, underscore.'],
            'discount_package_id' => ['type' => 'integer', 'description' => 'One of the packages from list_packages. Not together with washes.'],
            'washes' => ['type' => 'integer', 'minimum' => 0, 'description' => 'How many of the company\'s prepaid washes this car may use. Not together with discount_package_id.'],
        ];

        return [
            self::tool('list_vehicles', 'List cars', 'All cars of the company with driver, status (invited, active, blocked), package and washes left.',
                ['status' => ['type' => 'string', 'enum' => [FleetCar::STATUS_INVITED, FleetCar::STATUS_ACTIVE, FleetCar::STATUS_BLOCKED], 'description' => 'Only cars in this status.']], [], true),
            self::tool('get_vehicle', 'Get a car', 'One car by plate or by your own id.', $ref, ['ref'], true),
            self::tool('list_packages', 'List packages', 'The discount packages the company can give its cars, with prices per body type and the monthly limit (null means unlimited).', [], [], true),
            self::tool('get_balance', 'Get wash balance', 'The company\'s prepaid washes: total, given to cars and free, per body type.', [], [], true),
            self::tool('add_vehicle', 'Add a car', 'Adds one car to the company and sends the driver an invite SMS. Ask the user to confirm the driver\'s phone first.',
                $car, ['plate', 'brand', 'model', 'year', 'body_type', 'driver_name', 'driver_surname', 'phone'], false),
            self::tool('update_vehicle', 'Change a car', 'Changes only the fields sent: car details, driver, insurance, own id, package or washes. Another phone changes the driver.',
                $ref + $car + ['mode' => ['type' => 'string', 'enum' => FleetCar::MODES, 'description' => 'washes: the car uses prepaid washes; discount: it uses a discount package.']], ['ref'], false),
            self::tool('set_vehicle_blocked', 'Block or unblock a car', 'blocked true stops the service for the car, false brings it back. Washes and driver stay.',
                $ref + ['blocked' => ['type' => 'boolean']], ['ref', 'blocked'], false),
        ];
    }

    /** What is wrong with the arguments, or null. */
    public static function invalid(array $tool, array $arguments): ?string
    {
        $properties = (array) $tool['inputSchema']['properties'];
        foreach ($tool['inputSchema']['required'] ?? [] as $name) {
            if (! array_key_exists($name, $arguments)) {
                return "Missing argument: $name";
            }
        }
        foreach ($arguments as $name => $value) {
            $schema = $properties[$name] ?? null;
            if ($schema === null) {
                return "Unknown argument: $name";
            }
            $typed = match ($schema['type']) {
                'integer' => is_int($value),
                'boolean' => is_bool($value),
                default => is_string($value),
            };
            if (! $typed || (isset($schema['enum']) && ! in_array($value, $schema['enum'], true))) {
                return "Invalid argument: $name";
            }
        }

        return null;
    }

    /** @return array{data: array<string, mixed>, error: bool} */
    public static function call(string $name, array $arguments, CorporateClient $client): array
    {
        $ref = (string) ($arguments['ref'] ?? '');
        unset($arguments['ref']);
        $status = $arguments['status'] ?? null;
        $request = Request::create('/', 'POST', $name === 'list_vehicles' ? [] : $arguments);
        $request->attributes->set('corporate', $client);
        $api = app(CorporateFleetController::class);

        try {
            $response = match ($name) {
                'list_vehicles' => $api->index($request),
                'get_vehicle' => $api->show($request, $ref),
                'list_packages' => $api->discounts($request),
                'get_balance' => $api->balance($request),
                'add_vehicle' => $api->store($request),
                'update_vehicle', 'set_vehicle_blocked' => $api->update($request, $ref),
            };
        } catch (HttpResponseException $e) {
            $response = $e->getResponse();
        }
        /** @var JsonResponse $response */
        $data = $response->getData(true);
        if ($status !== null) {
            $data['vehicles'] = array_values(array_filter($data['vehicles'], fn (array $car) => $car['status'] === $status));
        }

        return ['data' => $data, 'error' => $response->getStatusCode() >= 400 || ($name === 'add_vehicle' && ($data['added'] ?? 0) === 0)];
    }

    private static function tool(string $name, string $title, string $description, array $properties, array $required, bool $readOnly): array
    {
        return [
            'name' => $name,
            'title' => $title,
            'description' => $description,
            'inputSchema' => ['type' => 'object', 'properties' => (object) $properties, 'additionalProperties' => false]
                + ($required === [] ? [] : ['required' => $required]),
            'annotations' => ['readOnlyHint' => $readOnly, 'openWorldHint' => false]
                + ($readOnly ? [] : ['destructiveHint' => $name !== 'add_vehicle', 'idempotentHint' => $name !== 'add_vehicle']),
        ];
    }
}
