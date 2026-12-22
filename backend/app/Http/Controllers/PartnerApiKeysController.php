<?php

namespace App\Http\Controllers;

use App\Mail\ApiKeyCodeMail;
use App\Models\CorporateClient;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\RateLimiter;

/** Company panel: the API keys, shown for a few minutes after a one-time code sent to the company's e-mail. */
class PartnerApiKeysController extends Controller
{
    private const CODE_MINUTES = 10;

    private const OPEN_MINUTES = 5;

    /** Wrong codes one sent code survives. */
    private const TRIES = 5;

    private const CODES_PER_HOUR = 5;

    /** Lives in lending/content/, a folder the server already serves, so no Caddy change is needed. */
    public static function docsUrl(): string
    {
        return rtrim((string) config('app.url'), '/').'/content/api-docs.html';
    }

    public function index(Request $request)
    {
        $corporate = $this->client($request);
        $open = $this->isOpen($request, $corporate);

        return response()->view('partner.api-keys', [
            'corporate' => $corporate,
            'email' => $this->email($corporate) === null ? null : self::maskEmail((string) $corporate->email),
            'codeSent' => Cache::has($this->codeKey($corporate)),
            'open' => $open,
            'liveKey' => $open ? $corporate->readableToken() : null,
            'testKey' => $open ? $corporate->testToken() : null,
            'minutes' => self::OPEN_MINUTES,
        ])->header('Cache-Control', 'no-store, private');
    }

    public function sendCode(Request $request): RedirectResponse
    {
        $corporate = $this->client($request);
        $email = $this->email($corporate);
        if ($email === null) {
            return $this->back()->withErrors(['code' => __('admin.api_no_email')]);
        }
        $minute = 'corp-key-minute:'.$corporate->id;
        $hour = 'corp-key-hour:'.$corporate->id;
        if (RateLimiter::tooManyAttempts($minute, 1) || RateLimiter::tooManyAttempts($hour, self::CODES_PER_HOUR)) {
            return $this->back()->withErrors(['code' => __('admin.api_code_wait')]);
        }
        RateLimiter::hit($minute, 60);
        RateLimiter::hit($hour, 3600);
        if (app()->isProduction() && in_array(config('mail.default'), ['log', 'array'], true)) {
            // Mail isn't set up on the server: don't claim that a code went out.
            Log::error('corporate_api_key_mail_not_configured');

            return $this->back()->withErrors(['code' => __('admin.api_code_failed')]);
        }
        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        try {
            Mail::to($email)->send(new ApiKeyCodeMail($code, self::CODE_MINUTES));
        } catch (\Throwable $e) {
            Log::warning('corporate_api_key_code_failed', ['client' => $corporate->id, 'exception' => $e::class]);

            return $this->back()->withErrors(['code' => __('admin.api_code_failed')]);
        }
        Cache::put($this->codeKey($corporate), $this->hash($corporate, $code), now()->addMinutes(self::CODE_MINUTES));
        RateLimiter::clear($this->triesKey($corporate));

        return $this->back()->with('message', __('admin.api_code_sent', ['minutes' => self::CODE_MINUTES]));
    }

    public function open(Request $request): RedirectResponse
    {
        $corporate = $this->client($request);
        $code = preg_replace('/\D/', '', (string) $request->input('code')) ?? '';
        // Counted before the check, so parallel guesses can't share one try.
        if (RateLimiter::hit($this->triesKey($corporate), self::CODE_MINUTES * 60) > self::TRIES) {
            Cache::forget($this->codeKey($corporate));

            return $this->back()->withErrors(['code' => __('admin.api_code_wrong')]);
        }
        $saved = Cache::get($this->codeKey($corporate));
        if (! is_string($saved) || ! hash_equals($saved, $this->hash($corporate, $code))
            || Cache::pull($this->codeKey($corporate)) === null) {
            return $this->back()->withErrors(['code' => __('admin.api_code_wrong')]);
        }
        $request->session()->put('corporate_keys_open', ['id' => $corporate->id, 'until' => now()->addMinutes(self::OPEN_MINUTES)->timestamp]);
        Log::info('corporate_api_key_viewed', ['client' => $corporate->id]);

        return $this->back();
    }

    /** A new live key; the old one stops at once. Needs the code, like seeing the key does. */
    public function reset(Request $request): RedirectResponse
    {
        $corporate = $this->client($request);
        if (! $this->isOpen($request, $corporate)) {
            return $this->back()->withErrors(['code' => __('admin.api_code_wrong')]);
        }
        $corporate->forceFill(['api_token' => CorporateClient::makeToken()])->save();

        return $this->back()->with('message', __('admin.corporate_token_reset'));
    }

    private function isOpen(Request $request, CorporateClient $corporate): bool
    {
        $open = $request->session()->get('corporate_keys_open');

        return is_array($open) && (int) ($open['id'] ?? 0) === (int) $corporate->id && (int) ($open['until'] ?? 0) > now()->timestamp;
    }

    private function email(CorporateClient $corporate): ?string
    {
        return filter_var((string) $corporate->email, FILTER_VALIDATE_EMAIL) ?: null;
    }

    /** ab•••@example.com */
    private static function maskEmail(string $email): string
    {
        [$name, $domain] = explode('@', $email, 2);

        return mb_substr($name, 0, min(2, max(1, mb_strlen($name) - 1))).'•••@'.$domain;
    }

    /** Tied to the company and the e-mail it was sent to. */
    private function hash(CorporateClient $corporate, string $code): string
    {
        return hash_hmac('sha256', $corporate->id.'|'.$corporate->email.'|'.$code, (string) config('app.key'));
    }

    private function codeKey(CorporateClient $corporate): string
    {
        return 'corp-key-code:'.$corporate->id;
    }

    private function triesKey(CorporateClient $corporate): string
    {
        return 'corp-key-tries:'.$corporate->id;
    }

    private function back(): RedirectResponse
    {
        return redirect()->route('partner.api_keys');
    }

    private function client(Request $request): CorporateClient
    {
        return $request->attributes->get('corporate');
    }
}
