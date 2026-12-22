<?php

namespace App\Http\Middleware;

use App\Models\CorporateClient;
use App\Services\CorporateSandbox;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** The company behind an API key (Bearer or X-Api-Key). A test key gets a demo company and saves nothing. */
class CorporateApi
{
    public function handle(Request $request, Closure $next): Response
    {
        $key = (string) ($request->bearerToken() ?: $request->header('X-Api-Key'));
        $test = $key === '' ? null : CorporateClient::findByTestToken($key);
        $client = $test ?? ($key === '' ? null : CorporateClient::findByToken($key));
        if (! $client) {
            return $this->refuse('Unauthorized', 401);
        }
        if (! $test && (! $client->api_token_used_at || $client->api_token_used_at->lt(now()->subMinutes(5)))) {
            $client->forceFill(['api_token_used_at' => now()])->saveQuietly();
        }
        if ($client->ban) {
            return $this->refuse('Account is blocked', 403);
        }
        if ($client->password_must_change) {
            return $this->refuse('Password change required', 403);
        }

        if ($test) {
            return CorporateSandbox::run(function (CorporateClient $demo) use ($request, $next) {
                $request->attributes->set('corporate', $demo);

                return $next($request);
            });
        }
        $request->attributes->set('corporate', $client);

        return $next($request);
    }

    private function refuse(string $message, int $status): Response
    {
        return response()->json(['ok' => false, 'message' => $message], $status);
    }
}
