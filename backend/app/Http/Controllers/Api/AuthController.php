<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Middleware\EnsureApiSession;
use App\Jobs\SendSms;
use App\Models\User;
use App\Models\UserPushToken;
use App\Services\AccountDeletion;
use App\Services\FleetInvites;
use App\Services\Security\ActionGrantService;
use App\Services\Security\AppAccess;
use App\Services\Security\AuthChallengeException;
use App\Services\Security\FleetLoginLinks;
use App\Services\Security\RefreshTokens;
use App\Services\Security\SmsChallengeService;
use App\Services\Sms\IssuedSms;
use App\Services\Sms\SmsStatus;
use App\Services\Sms\SmsUserMessage;
use App\Support\Phone;
use App\Support\SessionRevoker;
use Illuminate\Contracts\Cache\LockTimeoutException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Tymon\JWTAuth\Facades\JWTAuth;

class AuthController extends Controller
{
    public function __construct(private RefreshTokens $refreshTokens) {}

    /**
     * POST /api/auth/code. Sign-in step 1 (2026-12-18): a one-time SMS code to the phone. Only fleet drivers and
     * car-wash staff get one (AppAccess); a driver's account is made here the first time. No password.
     */
    public function authCode(Request $request, SmsChallengeService $sms)
    {
        Phone::matchStored($request);
        $phone = Phone::normalize((string) $request->input('phone'));
        if ($phone === null) {
            return response()->json(['success' => false, 'error' => 'ნომრის ფორმატი არასწორია.'], 422);
        }

        $user = User::query()->where('phone', (string) $request->input('phone'))->first()
            ?? User::query()->where('phone', $phone)->first();
        $access = AppAccess::forPhone($phone, $user);
        if ($access !== AppAccess::OK) {
            return AppAccess::denied($access);
        }
        if ($user?->ban) {
            return response()->json(['success' => false, 'code' => 'blocked', 'error' => 'ანგარიში დაბლოკილია.'], 403);
        }

        $createdNow = false;
        if (! $user) {
            try {
                $user = $this->newDriver($phone);
                $createdNow = true;
            } catch (UniqueConstraintViolationException) {
                $user = User::query()->where('phone', $phone)->first();
                if (! $user) {
                    return response()->json(['success' => false, 'error' => 'Please try again.'], 409);
                }
            }
        }

        $reviewCode = (string) config('security.review_code');
        if ($reviewCode !== '' && preg_match('/^\d{6}$/', $reviewCode) && Phone::normalize((string) config('security.review_phone')) === $phone) {
            return response()->json([
                'success' => true,
                'temp_code' => $sms->issueWithoutSms($user, 'login', $reviewCode),
                'delivery' => SmsStatus::Accepted->value,
                'message' => 'მოთხოვნა მიღებულია. შეიყვანეთ კოდი, როცა შეტყობინება მოგივათ.',
            ]);
        }

        try {
            $issued = $sms->issueQueued($user, 'login');
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        return $this->smsJson($issued, $createdNow, $user);
    }

    /** POST /api/auth/verify. Sign-in step 2: the SMS code gives a session. */
    public function authVerify(Request $request, SmsChallengeService $sms)
    {
        $validator = Validator::make($request->all(), [
            'temp_code' => 'required|string',
            'code' => 'required|digits:6',
        ]);
        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => 'კოდი არასწორია.'], 422);
        }

        try {
            $row = $sms->verify((string) $request->temp_code, (string) $request->code, 'login');
        } catch (AuthChallengeException $e) {
            return response()->json(['success' => false, 'error' => 'კოდი არასწორია ან ვადა გაუვიდა.'], $e->status);
        }

        $user = $row->user;
        if (! $user) {
            return response()->json(['success' => false, 'error' => 'კოდი არასწორია ან ვადა გაუვიდა.'], 422);
        }

        return $this->signIn($user);
    }

    /**
     * POST /api/auth/link. The one-time link from a company's invite SMS (autopass.ge/i/<token>), opened in the
     * app: it signs in the car's driver, once.
     */
    public function authLink(Request $request)
    {
        $phone = FleetLoginLinks::consume((string) $request->input('token'));
        if ($phone === null) {
            return response()->json([
                'success' => false,
                'code' => 'link_invalid',
                'error' => 'ეს ლინკი აღარ მოქმედებს. შედით ნომრით და SMS კოდით.',
            ], 422);
        }

        $user = User::query()->where('phone', $phone)->first();
        if (! $user) {
            try {
                $user = $this->newDriver($phone);
            } catch (UniqueConstraintViolationException) {
                $user = User::query()->where('phone', $phone)->firstOrFail();
            }
        }

        return $this->signIn($user);
    }

    /** The checks every passwordless sign-in shares, then a new session. */
    private function signIn(User $user): JsonResponse
    {
        if ($user->ban) {
            return response()->json(['success' => false, 'code' => 'blocked', 'error' => 'ანგარიში დაბლოკილია.'], 403);
        }
        $access = AppAccess::forUser($user);
        if ($access !== AppAccess::OK) {
            return AppAccess::denied($access);
        }

        if ($user->phone_verified_at === null) {
            $user->forceFill(['phone_verified_at' => now()])->save();
        }

        $family = bin2hex(random_bytes(16));
        [, , $cookie] = $this->refreshTokens->start($user->fresh(), $family);
        $token = JWTAuth::claims(['sess' => now()->timestamp, 'sid' => $family])->fromUser($user->fresh());
        // An account deleted in the app less than 90 days ago comes back by signing in with the same phone.
        $restored = AccountDeletion::restore($user);
        FleetInvites::activateFor($user);

        return response()->json([
            'success' => true,
            'access_token' => $token,
            'token_type' => 'bearer',
            'expires_in' => auth('api')->factory()->getTTL() * 60,
            'user' => $user->fresh(),
            'restored' => $restored,
        ])->withCookie($cookie);
    }

    private function newDriver(string $phone): User
    {
        return User::query()->forceCreate([
            'name' => null,
            'surname' => null,
            'email' => null,
            'phone' => $phone,
            'password' => Str::password(40),
            'password_set_at' => null, // nobody knows this password: the app offers to set one
            'date_of_birth' => null,
            'role' => User::ROLE_USER,
            'referral_id' => null,
            'ref_code' => $this->newRefCode(),
        ]);
    }

    public function register(Request $request, SmsChallengeService $sms)
    {
        Phone::prepare($request);
        $validator = Validator::make($request->all(), [
            'phone' => ['required', 'regex:'.Phone::RULE],
        ], [
            'phone.regex' => 'Неверный формат',
            'phone.required' => 'Неверный формат',
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => $validator->errors()], 422);
        }

        $existing = User::query()->where('phone', $request->phone)->first();
        // Old app builds still call /register: it, too, is only for numbers a company added (2026-12-18).
        $access = AppAccess::forPhone((string) $request->phone, $existing);
        if ($access !== AppAccess::OK) {
            return AppAccess::denied($access);
        }
        if ($existing && $existing->phone_verified_at) {
            // Same answer as for a new number, so /register can't be used to list customers.
            return $this->decoySmsJson(hashLikeNewUser: true);
        }

        $createdNow = false;
        if (! $existing) {
            $referralId = null;
            if ($request->filled('code')) {
                $referralId = User::query()->where('ref_code', $request->code)->value('id');
            }

            try {
                $existing = User::query()->forceCreate([
                    'name' => null,
                    'surname' => null,
                    'email' => null,
                    'phone' => $request->phone,
                    'password' => Str::password(40),
                    'date_of_birth' => null,
                    'role' => User::ROLE_USER,
                    'referral_id' => $referralId,
                    'ref_code' => $this->newRefCode(),
                ]);
                $createdNow = true;
            } catch (UniqueConstraintViolationException) {
                // A parallel /register created this number first: continue with that row (its
                // SMS lock / resend window answers this request), never a 500.
                $existing = User::query()->where('phone', $request->phone)->first();
                if (! $existing) {
                    return response()->json(['success' => false, 'error' => 'Please try again.'], 409);
                }
                if ($existing->phone_verified_at) {
                    return $this->decoySmsJson(hashLikeNewUser: true);
                }
            }
        }

        try {
            $issued = $sms->issueQueued($existing, 'verify');
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        return $this->smsJson($issued, $createdNow, $existing);
    }

    public function verify(Request $request, SmsChallengeService $sms)
    {
        $validator = Validator::make($request->all(), [
            'temp_code' => 'required|string',
            'code' => 'required|digits:6',
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => 'Неверные данные либо код из смс. Повторите попытку позже.'], 422);
        }

        try {
            $setup = $sms->verifyAndGrant((string) $request->temp_code, (string) $request->code, 'verify', 'set_password');
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        return response()->json([
            'success' => true,
            'setup_token' => $setup,
            'message' => 'Номер подтверждён. Установите пароль.',
        ]);
    }

    public function set_password(Request $request, ActionGrantService $grants)
    {
        $validator = Validator::make($request->all(), [
            'setup_token' => 'required|string|min:20',
            'password' => 'required|string|min:'.self::PASSWORD_MIN.'|max:128',
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => self::passwordRuleText()], 422);
        }

        $user = $grants->consume((string) $request->setup_token, 'set_password');
        if (! $user) {
            return response()->json(['success' => false, 'error' => 'Срок подтверждения истёк. Повторите регистрацию.'], 422);
        }

        $user->password = $request->password;
        $user->phone_verified_at = now();
        $user->token_version = (int) $user->token_version + 1;
        $user->save();

        [$refresh, $family, $cookie] = $this->refreshTokens->start($user->fresh());
        $token = JWTAuth::claims(['sess' => now()->timestamp, 'sid' => $family])->fromUser($user->fresh());
        FleetInvites::activateFor($user);

        return response()->json([
            'success' => true,
            'message' => 'Пароль успешно установлен',
            'access_token' => $token,
            'token_type' => 'bearer',
            'expires_in' => auth('api')->factory()->getTTL() * 60,
            'user' => $user->fresh(),
        ])->withCookie($cookie);
    }

    public function login(Request $request)
    {
        Phone::matchStored($request);
        $validator = Validator::make($request->all(), [
            'phone' => 'required|string',
            // No length rule here: older passwords of 6-7 characters still sign in. New ones need PASSWORD_MIN.
            'password' => 'required|string|max:255',
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => $validator->errors()], 422);
        }

        $user = User::query()->where('phone', $request->phone)->first();
        if (! $user) {
            return response()->json(['success' => false, 'error' => 'Не верный логин либо пароль.'], 401);
        }

        // Account state is only revealed after the password matched, so it can't be used to list numbers.
        if (! Hash::check((string) $request->password, (string) $user->password)) {
            return response()->json(['success' => false, 'error' => 'Не верный логин либо пароль.'], 401);
        }

        if ((int) $user->role === User::ROLE_USER && $user->phone_verified_at === null) {
            return response()->json(['success' => false, 'error' => 'Account is not confirmed'], 403);
        }

        if ($user->ban) {
            return response()->json(['success' => false, 'error' => 'Account is blocked'], 403);
        }

        $access = AppAccess::forUser($user);
        if ($access !== AppAccess::OK) {
            return AppAccess::denied($access);
        }

        if ($user->password_reset_required) {
            return response()->json([
                'success' => false,
                'error' => 'Password reset required',
                'password_reset_required' => true,
            ], 403);
        }

        $family = bin2hex(random_bytes(16));
        if (! $token = JWTAuth::claims(['sess' => now()->timestamp, 'sid' => $family])->attempt($request->only('phone', 'password'))) {
            return response()->json(['success' => false, 'error' => 'Не верный логин либо пароль.'], 401);
        }
        [, , $cookie] = $this->refreshTokens->start($user->fresh(), $family);
        // An account deleted in the app less than 90 days ago comes back by signing in with the same phone.
        $restored = AccountDeletion::restore($user);
        FleetInvites::activateFor($user);

        return response()->json([
            'success' => true,
            'access_token' => $token,
            'token_type' => 'bearer',
            'expires_in' => auth('api')->factory()->getTTL() * 60,
            'user' => auth('api')->user(),
            'restored' => $restored,
        ])->withCookie($cookie);
    }

    /**
     * POST /api/refresh. Preferred: the httpOnly refresh cookie (no Authorization header needed,
     * works after the access token expired); the cookie is rotated on every call. Legacy
     * fallback without the cookie: a still-valid bearer token is rotated as before.
     * See docs/auth-contract.md.
     */
    public function refresh(Request $request)
    {
        $presented = $request->cookie(RefreshTokens::COOKIE);
        if (is_string($presented) && $presented !== '') {
            return $this->refreshFromCookie($presented);
        }

        auth()->shouldUse('api');
        if (! auth('api')->check()) {
            return response()->json(['success' => false, 'error' => 'Unauthorized'], 401);
        }

        return app(EnsureApiSession::class)->handle($request, fn () => $this->refreshFromBearer());
    }

    private function refreshFromCookie(string $presented): JsonResponse
    {
        // Parallel refreshes with one cookie (several tabs) wait for each other briefly; the
        // later ones then take the grace path in RefreshTokens::consume().
        $lock = Cache::lock('refresh-cookie:'.hash('sha256', $presented), 10);
        try {
            $lock->block(5);
        } catch (LockTimeoutException) {
            return response()->json(['success' => false, 'error' => 'Refresh already in progress'], 409);
        }
        try {
            $consumed = $this->refreshTokens->consume($presented);
            if (! $consumed) {
                return response()->json(['success' => false, 'error' => 'Unauthorized'], 401)
                    ->withCookie($this->refreshTokens->forget());
            }
            [$user, $family, $sess] = $consumed;
            // A driver whose company took the car away (or blocked it) is signed out at the next refresh.
            $access = AppAccess::forUser($user);
            if ($access !== AppAccess::OK) {
                $this->refreshTokens->revokeFamily($family);

                return AppAccess::denied($access)->withCookie($this->refreshTokens->forget());
            }
            [, , $cookie] = $this->refreshTokens->start($user, $family, $sess);
            $token = JWTAuth::claims(['sess' => $sess, 'sid' => $family])->fromUser($user);
        } finally {
            $lock->release();
        }

        return response()->json([
            'success' => true,
            'access_token' => $token,
            'token_type' => 'bearer',
            'expires_in' => auth('api')->factory()->getTTL() * 60,
        ])->withCookie($cookie);
    }

    /**
     * POST /api/refresh/logout (public). Sits under the cookie's path, so it works with an
     * expired or missing access token: revokes the cookie's session and clears the cookie.
     * Also blacklists a still-valid bearer token if one is sent.
     */
    public function logoutByCookie(Request $request): JsonResponse
    {
        $presented = $request->cookie(RefreshTokens::COOKIE);
        if (is_string($presented)) {
            // Only the cookie's own account can drop a device token here, so nobody can unregister someone else's phone.
            $owner = $this->refreshTokens->userIdFor($presented);
            if ($owner !== null) {
                UserPushToken::forgetDevice($owner, $request->input('apns_token'));
            }
            $this->refreshTokens->revokeByToken($presented);
        }
        try {
            if ($token = JWTAuth::getToken()) {
                JWTAuth::setToken($token)->invalidate();
            }
        } catch (\Throwable) {
            // Expired or malformed access token: nothing to blacklist.
        }

        return response()->json(['success' => true, 'message' => 'Успешный выход'])
            ->withCookie($this->refreshTokens->forget());
    }

    /** Legacy body/bearer rotation (kept for clients that don't send the cookie yet). */
    private function refreshFromBearer(): JsonResponse
    {
        $user = auth('api')->user();
        $old = JWTAuth::getToken();
        if (! $user || ! $old) {
            return response()->json(['success' => false, 'error' => 'Unauthorized'], 401);
        }
        $payload = JWTAuth::setToken($old)->getPayload();

        // The login's first issue time travels with every rotated token, so refreshing
        // can't keep one stolen session alive forever.
        $sess = (int) ($payload->get('sess') ?: $payload->get('iat'));
        if (now()->timestamp - $sess > (int) config('security.session_max_minutes', 43200) * 60) {
            JWTAuth::setToken($old)->invalidate();

            return response()->json(['success' => false, 'error' => 'Session expired'], 401);
        }

        // One rotation per token: a parallel refresh of the same token is turned away, and
        // one that comes after finds the old token blacklisted.
        $lock = Cache::lock('jwt-refresh:'.$payload->get('jti'), 10);
        if (! $lock->get()) {
            return response()->json(['success' => false, 'error' => 'Refresh already in progress'], 409);
        }
        try {
            if (JWTAuth::manager()->getBlacklist()->has($payload)) {
                return response()->json(['success' => false, 'error' => 'Unauthorized'], 401);
            }
            $access = AppAccess::forUser($user);
            if ($access !== AppAccess::OK) {
                JWTAuth::setToken($old)->invalidate();
                $this->refreshTokens->revokeFamily($payload->get('sid'));

                return AppAccess::denied($access);
            }
            $family = $payload->get('sid') ?: bin2hex(random_bytes(16));
            $token = JWTAuth::claims(['sess' => $sess, 'sid' => $family])->fromUser($user);
            JWTAuth::setToken($old)->invalidate();
            // Moves legacy clients onto the cookie flow from here on.
            [, , $cookie] = $this->refreshTokens->start($user, $family, $sess);
        } finally {
            $lock->release();
        }

        return response()->json([
            'success' => true,
            'access_token' => $token,
            'token_type' => 'bearer',
            'expires_in' => auth('api')->factory()->getTTL() * 60,
        ])->withCookie($cookie);
    }

    public function logout(Request $request)
    {
        // This phone stops getting the account's pushes; the account's other phones keep theirs.
        UserPushToken::forgetDevice((int) auth()->id(), $request->input('apns_token'));
        $token = JWTAuth::getToken();
        if ($token) {
            $this->refreshTokens->revokeFamily(JWTAuth::setToken($token)->getPayload()->get('sid'));
            JWTAuth::invalidate($token);
        }
        auth()->logout();

        return response()->json(['success' => true, 'message' => 'Успешный выход'])
            ->withCookie($this->refreshTokens->forget());
    }

    public function changePhone(Request $request, SmsChallengeService $sms)
    {
        Phone::prepare($request);
        $validator = Validator::make($request->all(), [
            'phone' => ['required', 'regex:'.Phone::RULE],
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => $validator->errors()], 422);
        }

        // A number held by someone else gets the same answer and no SMS, so this can't be used to
        // tell which numbers are registered. The verify step still rejects it.
        if (User::query()->where('phone', $request->phone)->whereKeyNot(auth()->id())->exists()) {
            return $this->decoySmsJson();
        }

        try {
            $issued = $sms->issueQueued(auth()->user(), 'change', ['phone' => $request->phone], $request->phone);
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        return $this->smsJson($issued);
    }

    public function changePhoneVerify(Request $request, SmsChallengeService $sms)
    {
        Phone::prepare($request);
        $validator = Validator::make($request->all(), [
            'temp_code' => 'required|string',
            'code' => 'required|digits:6',
            'phone' => ['required', 'regex:'.Phone::RULE, 'unique:users,phone,'.auth()->id()],
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => 'Неверные данные либо код из смс. Повторите попытку позже.'], 422);
        }

        try {
            // Scoped to the signed-in user: someone else's code is neither accepted nor burned.
            $row = $sms->verify((string) $request->temp_code, (string) $request->code, 'change', (int) auth()->id());
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        if ((int) $row->user_id !== (int) auth()->id()) {
            return response()->json(['success' => false, 'error' => 'Неверные данные либо код из смс. Повторите попытку позже.'], 422);
        }

        $expected = $row->context['phone'] ?? null;
        if (! is_string($expected) || $expected !== $request->phone) {
            return response()->json(['success' => false, 'error' => 'Неверные данные либо код из смс. Повторите попытку позже.'], 422);
        }

        $user = auth()->user();
        $oldPhone = $user->phone;
        $user->phone = $request->phone;
        $user->save();
        // The company's driver phone is this account's phone (owner's rule, 2026-11-04): it follows the change.
        FleetInvites::phoneChanged($user, $oldPhone);

        return response()->json(['success' => true, 'message' => 'Номер телефона успешно изменён.']);
    }

    public function changePassword(Request $request, SmsChallengeService $sms)
    {
        Phone::matchStored($request);
        $validator = Validator::make($request->all(), [
            'phone' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => $validator->errors()], 422);
        }

        $user = User::query()->where('phone', $request->phone)->first();
        if (! $user || AppAccess::forUser($user) !== AppAccess::OK) {
            // Unknown number, or one no company has in its fleet: same answer, no SMS.
            return $this->decoySmsJson();
        }

        try {
            $issued = $sms->issueQueued($user, 'reset');
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        return $this->smsJson($issued);
    }

    public function changePasswordVerify(Request $request, SmsChallengeService $sms)
    {
        $validator = Validator::make($request->all(), [
            'temp_code' => 'required|string',
            'code' => 'required|digits:6',
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => $validator->errors()], 422);
        }

        try {
            $setup = $sms->verifyAndGrant((string) $request->temp_code, (string) $request->code, 'reset', 'reset_password');
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        return response()->json([
            'success' => true,
            'setup_token' => $setup,
            'message' => 'Код подтверждения верен. Теперь установите новый пароль.',
        ]);
    }

    public function changePasswordVerifySubmit(Request $request, ActionGrantService $grants)
    {
        $validator = Validator::make($request->all(), [
            'setup_token' => 'required|string|min:20',
            'password' => 'required|string|min:'.self::PASSWORD_MIN.'|max:128',
        ]);

        if ($validator->fails()) {
            return response()->json(['success' => false, 'error' => self::passwordRuleText()], 422);
        }

        $user = $grants->consume((string) $request->setup_token, 'reset_password');
        if (! $user) {
            return response()->json(['success' => false, 'error' => 'Неверный код подтверждения.'], 422);
        }

        $user->password = $request->password;
        $user->forceFill(['password_reset_required' => false]);
        $user->phone_verified_at = $user->phone_verified_at ?: now();
        $user->token_version = (int) $user->token_version + 1;
        $user->save();

        return response()->json(['success' => true, 'message' => 'Пароль успешно изменён. Можете войти.']);
    }

    /**
     * POST /api/password/code (signed in). Optional password sign-in (2026-12-26): setting or changing the password
     * from the profile is confirmed by an SMS code to the account's own number.
     */
    public function passwordCode(SmsChallengeService $sms)
    {
        try {
            $issued = $sms->issueQueued(auth()->user(), 'reset');
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }

        return $this->smsJson($issued);
    }

    /**
     * POST /api/password (signed in): {temp_code, code, password}. Sets the password, signs every other device
     * out, and hands this device a fresh session so it stays signed in.
     */
    public function passwordSet(Request $request, SmsChallengeService $sms)
    {
        $validator = Validator::make($request->all(), [
            'temp_code' => 'required|string',
            'code' => 'required|digits:6',
            'password' => 'required|string|min:'.self::PASSWORD_MIN.'|max:128',
        ]);
        if ($validator->fails()) {
            $error = $validator->errors()->has('password') ? self::passwordRuleText() : 'კოდი არასწორია.';

            return response()->json(['success' => false, 'error' => $error], 422);
        }

        try {
            // Scoped to the signed-in user: someone else's code is neither accepted nor burned.
            $row = $sms->verify((string) $request->temp_code, (string) $request->code, 'reset', (int) auth()->id());
        } catch (AuthChallengeException $e) {
            return $this->challengeError($e);
        }
        if ((int) $row->user_id !== (int) auth()->id()) {
            return response()->json(['success' => false, 'error' => 'კოდი არასწორია.'], 422);
        }

        /** @var User $user */
        $user = auth()->user();
        $user->password = (string) $request->password;
        $user->forceFill(['password_reset_required' => false])->save();
        SessionRevoker::user($user);

        return $this->signIn($user->fresh());
    }

    public const PASSWORD_MIN = 8;

    private static function passwordRuleText(): string
    {
        return 'პაროლი მინიმუმ '.self::PASSWORD_MIN.' სიმბოლო უნდა იყოს.';
    }

    public function deleteAccount(Request $request)
    {
        $user = auth()->user();
        // Kept for 90 days with everything on it and restored by signing in with the same phone; erased after
        // (AccountDeletion, owner's rule 2026-11-03).
        $eraseAt = AccountDeletion::request($user);
        $token = JWTAuth::getToken();
        if ($token) {
            JWTAuth::invalidate($token);
        }
        auth()->logout();

        return response()->json([
            'success' => true,
            'message' => 'Аккаунт удалён. Войдите с тем же номером в течение 90 дней, чтобы восстановить его.',
            'restore_days' => AccountDeletion::RESTORE_DAYS,
            'erase_at' => $eraseAt?->toIso8601String(),
        ]);
    }

    public function registerDevice(Request $request)
    {
        $request->validate([
            'type' => 'nullable|string|max:32',
        ]);

        return response()->json([
            'token' => (string) Str::uuid(),
        ]);
    }

    public function setDevicePushId(Request $request)
    {
        $data = $request->json()->all();
        $pushID = $data['push_id'] ?? null;
        if (! is_string($pushID) || $pushID === '') {
            return response()->json(['success' => false, 'error' => 'Invalid push id'], 422);
        }

        // Older builds send a OneSignal id here. Pushes go straight to Apple now (POST device/apns),
        // so it is not kept, and the device token the new app registered is not replaced.
        return response()->json(['success' => true]);
    }

    /**
     * Answer for numbers that must not be revealed (registered / unknown / taken). Mirrors the
     * real path's work: a queued SMS job (a no-op here) and, for /register, the bcrypt a new
     * account costs. The real paths never call the gateway inline either (issueQueued).
     */
    private function decoySmsJson(bool $hashLikeNewUser = false): JsonResponse
    {
        if ($hashLikeNewUser) {
            Hash::make(Str::random(16));
        }
        SendSms::dispatch();
        $simulated = SmsChallengeService::queuedStatus() === SmsStatus::Simulated;

        return response()->json([
            'success' => true,
            'temp_code' => bin2hex(random_bytes(16)),
            'delivery' => $simulated ? SmsStatus::Simulated->value : SmsStatus::Accepted->value,
            'message' => $simulated
                ? 'კოდი შეიქმნა სატესტო რეჟიმში.'
                : 'მოთხოვნა მიღებულია. შეიყვანეთ კოდი, როცა შეტყობინება მოგივათ.',
        ]);
    }

    private function smsJson(IssuedSms $issued, bool $rollbackNewUser = false, ?User $user = null): JsonResponse
    {
        $status = $issued->result->status;
        if ($status === SmsStatus::Failed && $rollbackNewUser && $user) {
            $user->delete();
        }

        if ($status === SmsStatus::Simulated || $status === SmsStatus::Accepted) {
            return response()->json([
                'success' => true,
                'temp_code' => $issued->publicId,
                'delivery' => $status->value,
                'message' => $status === SmsStatus::Simulated
                    ? 'კოდი შეიქმნა სატესტო რეჟიმში.'
                    : 'მოთხოვნა მიღებულია. შეიყვანეთ კოდი, როცა შეტყობინება მოგივათ.',
            ]);
        }

        $payload = [
            'success' => false,
            'delivery' => $status->value,
            'error' => SmsUserMessage::forResult($issued->result),
        ];
        if ($status === SmsStatus::Unknown) {
            $payload['temp_code'] = $issued->publicId;
        }

        return response()->json($payload, $status === SmsStatus::Unknown ? 503 : 422);
    }

    // A shared code would pay one inviter's referral points to another. The column is 5 chars with no
    // unique index, so draw from A-Z0-9 (the app and /ref accept any 5 letters or digits) and skip taken ones.
    private function newRefCode(): string
    {
        do {
            $code = strtoupper(Str::random(5));
        } while (User::query()->where('ref_code', $code)->exists());

        return $code;
    }

    private function challengeError(AuthChallengeException $e): JsonResponse
    {
        $message = $e->reason === 'resend'
            ? 'СМС уже отправлялось ранее. Пожалуйста, подождите перед повторной отправкой.'
            : 'Неверные данные либо код из смс. Повторите попытку позже.';

        return response()->json(['success' => false, 'error' => $message], $e->status);
    }
}
