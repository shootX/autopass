<?php

namespace App\Services\Security;

use App\Models\FleetCar;
use App\Models\User;
use App\Support\Phone;
use Illuminate\Http\JsonResponse;

/**
 * Who may use the app (owner's rule, 2026-12-18): drivers of corporate fleet cars and the car-wash staff.
 * Nobody signs up on their own; a number gets in once a company names it as a car's driver.
 * Off (SECURITY_FLEET_ONLY_LOGIN=false) the app is open to every number, as before.
 */
class AppAccess
{
    public const OK = 'ok';

    /** No company has this number on any car. */
    public const NOT_IN_FLEET = 'not_in_fleet';

    /** The number is on company cars, but every one of them, or its company, is blocked. */
    public const BLOCKED = 'fleet_blocked';

    public static function enforced(): bool
    {
        return (bool) config('security.fleet_only_login', true);
    }

    /** For a number that may not have an account yet. */
    public static function forPhone(?string $phone, ?User $user = null): string
    {
        if (! self::enforced()) {
            return self::OK;
        }
        if ($user && (int) $user->role !== User::ROLE_USER) {
            return self::OK;
        }

        $normalized = Phone::normalize($phone ?? $user?->phone);
        $cars = FleetCar::query()
            ->with('client:id,ban')
            ->where(function ($query) use ($normalized, $user) {
                $query->whereRaw('1 = 0');
                if ($normalized !== null) {
                    $query->orWhere('driver_phone', $normalized);
                }
                if ($user) {
                    $query->orWhere('user_id', $user->id);
                }
            })
            ->get(['id', 'corporate_client_id', 'status', 'driver_phone', 'user_id']);

        if ($cars->isEmpty()) {
            return self::NOT_IN_FLEET;
        }

        $open = $cars->contains(fn (FleetCar $car) => $car->status !== FleetCar::STATUS_BLOCKED && $car->client && ! $car->client->ban);

        return $open ? self::OK : self::BLOCKED;
    }

    public static function forUser(User $user): string
    {
        return self::forPhone($user->phone, $user);
    }

    public static function message(string $reason): string
    {
        return match ($reason) {
            self::BLOCKED => 'თქვენი წვდომა კომპანიამ შეაჩერა. მიმართეთ თქვენს კომპანიას.',
            default => 'ეს ნომერი არცერთ კომპანიას არ აქვს დამატებული. მიმართეთ თქვენს კომპანიას.',
        };
    }

    public static function denied(string $reason): JsonResponse
    {
        return response()->json([
            'success' => false,
            'code' => $reason,
            'error' => self::message($reason),
        ], 403);
    }
}
