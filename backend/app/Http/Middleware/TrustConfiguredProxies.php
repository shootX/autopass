<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Middleware\TrustProxies;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\IpUtils;

/**
 * X-Forwarded-* is honoured only from the proxies in TRUSTED_PROXIES (comma-separated IPs/CIDRs,
 * or '*'). Empty = trust nobody, so rate limits key on the real peer address.
 *
 * Behind Cloudflare (2026-12-29): when the address that reached us is one of Cloudflare's own ranges, the visitor
 * is the one Cloudflare names in CF-Connecting-IP. Only Cloudflare can send from those ranges, so the header can't
 * be faked by calling the server directly. Without this every visitor shared a handful of Cloudflare addresses and
 * every per-IP limit (SMS codes, sign-in) was shared by all users. SECURITY_CLOUDFLARE_CLIENT_IP=false turns it off.
 */
class TrustConfiguredProxies extends TrustProxies
{
    /** https://www.cloudflare.com/ips-v4 and /ips-v6 (checked 2026-12-29). */
    public const CLOUDFLARE = [
        '173.245.48.0/20', '103.21.244.0/22', '103.22.200.0/22', '103.31.4.0/22', '141.101.64.0/18', '108.162.192.0/18',
        '190.93.240.0/20', '188.114.96.0/20', '197.234.240.0/22', '198.41.128.0/17', '162.158.0.0/15', '104.16.0.0/13',
        '104.24.0.0/14', '172.64.0.0/13', '131.0.72.0/22',
        '2400:cb00::/32', '2606:4700::/32', '2803:f800::/32', '2405:b500::/32', '2405:8100::/32', '2a06:98c0::/29', '2c0f:f248::/32',
    ];

    public function handle(Request $request, Closure $next)
    {
        return parent::handle($request, function (Request $request) use ($next) {
            self::useCloudflareClient($request);

            return $next($request);
        });
    }

    public static function useCloudflareClient(Request $request): void
    {
        if (! config('security.cloudflare_client_ip', true)) {
            return;
        }
        $peer = $request->ip();
        $visitor = trim((string) $request->headers->get('CF-Connecting-IP'));
        if ($peer === null || $visitor === '' || filter_var($visitor, FILTER_VALIDATE_IP) === false
            || ! IpUtils::checkIp($peer, self::CLOUDFLARE)) {
            return;
        }
        // The visitor becomes the peer; it is no trusted proxy, so ip() answers it and nothing behind it.
        $request->server->set('REMOTE_ADDR', $visitor);
        $request->headers->remove('X-Forwarded-For');
    }

    protected function proxies()
    {
        $value = trim((string) config('security.trusted_proxies', ''));
        if ($value === '') {
            return null;
        }
        if ($value === '*') {
            return '*';
        }

        return array_values(array_filter(array_map('trim', explode(',', $value))));
    }
}
