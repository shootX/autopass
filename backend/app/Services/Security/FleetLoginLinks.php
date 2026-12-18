<?php

namespace App\Services\Security;

use App\Models\FleetCar;
use App\Models\FleetLoginLink;
use App\Support\Phone;
use Illuminate\Support\Facades\DB;

/**
 * The one-time sign-in link in a company's invite SMS. The token is 16 random bytes (base64url, 22 chars);
 * only its SHA-256 is stored. Opening the web page never spends it: link previews and SMS scanners open
 * links too. Only the app's POST /api/auth/link does.
 */
class FleetLoginLinks
{
    /** A new link for the car's current driver; the car's older unused links stop working. */
    public static function issue(FleetCar $car): ?string
    {
        $phone = Phone::normalize($car->driver_phone);
        if ($phone === null) {
            return null;
        }

        $token = rtrim(strtr(base64_encode(random_bytes(16)), '+/', '-_'), '=');
        DB::transaction(function () use ($car, $phone, $token) {
            FleetLoginLink::query()->where('fleet_car_id', $car->id)->whereNull('used_at')->delete();
            FleetLoginLink::query()->forceCreate([
                'fleet_car_id' => $car->id,
                'phone' => $phone,
                'token_hash' => self::hash($token),
                'expires_at' => now()->addHours(max(1, (int) config('security.invite_link_ttl_hours', 72))),
            ]);
        });

        return $token;
    }

    public static function url(string $token): string
    {
        return rtrim((string) config('app.url'), '/').'/i/'.$token;
    }

    /**
     * Spends the token and returns the phone it signs in, or null. It works only while the car still has
     * that driver and is not blocked, and its company is not blocked.
     */
    public static function consume(string $token): ?string
    {
        if (! preg_match('/^[A-Za-z0-9_-]{16,64}$/', $token)) {
            return null;
        }

        return DB::transaction(function () use ($token) {
            $link = FleetLoginLink::query()->where('token_hash', self::hash($token))->lockForUpdate()->first();
            if (! $link || $link->used_at || $link->expires_at->lte(now())) {
                return null;
            }
            $link->forceFill(['used_at' => now()])->save();

            $car = FleetCar::query()->with('client:id,ban')->find($link->fleet_car_id);
            if (! $car || $car->driver_phone !== $link->phone || $car->status === FleetCar::STATUS_BLOCKED || ! $car->client || $car->client->ban) {
                return null;
            }

            return $link->phone;
        });
    }

    private static function hash(string $token): string
    {
        return hash('sha256', $token);
    }
}
