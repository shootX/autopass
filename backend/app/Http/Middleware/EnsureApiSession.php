<?php

namespace App\Http\Middleware;

use App\Models\User;
use App\Services\Security\AppAccess;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Symfony\Component\HttpFoundation\Response;
use Tymon\JWTAuth\Facades\JWTAuth;

class EnsureApiSession
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if (! $user) {
            return response()->json(['success' => false, 'error' => 'Unauthenticated'], 401);
        }

        if ($user->ban) {
            return response()->json(['success' => false, 'error' => 'Unauthenticated'], 401);
        }

        $claim = JWTAuth::parseToken()->getPayload()->get('tv');
        $version = $claim === null ? 0 : (int) $claim;
        if ($version !== (int) $user->token_version) {
            return response()->json(['success' => false, 'error' => 'Unauthenticated'], 401);
        }

        if ((int) $user->role === User::ROLE_USER && $user->phone_verified_at === null) {
            return response()->json(['success' => false, 'error' => 'Account is not confirmed'], 403);
        }

        // A driver the company took off the car (or blocked) loses the app within a minute, not when the
        // 24-hour access token runs out. 401 makes the app refresh, and the refresh answers why and signs out.
        if ((int) $user->role === User::ROLE_USER && AppAccess::enforced()) {
            $access = Cache::remember('app-access:'.$user->id, 60, fn () => AppAccess::forUser($user));
            if ($access !== AppAccess::OK) {
                return response()->json(['success' => false, 'code' => $access, 'error' => 'Unauthenticated'], 401);
            }
        }

        return $next($request);
    }
}
