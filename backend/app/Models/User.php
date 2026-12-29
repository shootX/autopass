<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use App\Jobs\SendPush;
use App\Mail\PasswordResetMail;
use App\Support\Phone;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Illuminate\Support\Facades\Mail;
use Throwable;
use Tymon\JWTAuth\Contracts\JWTSubject;

class User extends Authenticatable implements JWTSubject
{
    /** @use HasFactory<UserFactory> */
    use HasFactory, Notifiable;

    /**
     * The attributes that are mass assignable.
     *
     * @var list<string>
     */
    protected $fillable = [
        'name',
        'surname',
        'email',
        'password',
        'date_of_birth',
        'phone',
        'sex',
        'enable_push_wash_appointment',
        'enable_push_renewal_subscription',
        'enable_push_special_promotions',
    ];
    // role, phone_verified_at, referral_id, ref_code, points, ban, token_version, pending_email are set
    // explicitly (forceFill / property assignment) by server code only.

    public const ROLE_USER = 0; // Пользователь мойки

    public const ROLE_MANAGER = 1; // Менеджер мойки

    public const ROLE_ADMIN = 2; // Администратор системы

    /**
     * The attributes that should be hidden for serialization.
     *
     * @var list<string>
     */
    protected $hidden = [
        'password',
        'remember_token',
        'referral_id',
        'token_version',
        'deletion_requested_at',
        'password_set_at',
    ];

    protected $appends = [
        'referrals_count',
        'has_password',
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'phone_verified_at' => 'datetime',
            'deletion_requested_at' => 'datetime',
            'password_set_at' => 'datetime',
            'password' => 'hashed',
            'points' => 'integer',
            'enable_push_special_promotions' => 'boolean',
            'enable_push_renewal_subscription' => 'boolean',
            'enable_push_wash_appointment' => 'boolean',
            'ban' => 'boolean',
            'date_of_birth' => 'date',
            'referrals_count' => 'integer',
        ];
    }

    /** Forgot-password link, sent in the Autopass brand frame instead of Laravel's default mail. */
    public function sendPasswordResetNotification($token): void
    {
        $url = route('password.reset', ['token' => $token, 'email' => $this->getEmailForPasswordReset()]);
        $minutes = (int) config('auth.passwords.'.config('auth.defaults.passwords').'.expire', 60);

        Mail::to($this->getEmailForPasswordReset())->send(new PasswordResetMail($url, $minutes));
    }

    public function getJWTIdentifier()
    {
        return $this->getKey();
    }

    public function getJWTCustomClaims()
    {
        return [
            'tv' => (int) $this->token_version,
        ];
    }

    public function referral(): BelongsTo
    {
        return $this->belongsTo(User::class, 'referral_id');
    }

    public function referrals(): HasMany
    {
        return $this->hasMany(User::class, 'referral_id');
    }

    public function getReferralsCountAttribute(): int
    {
        return User::where('referral_id', $this->id)->count() ?? 0;
    }

    public function appointments(): HasMany
    {
        return $this->hasMany(Appointment::class, 'user_id');
    }

    public function cars(): HasMany
    {
        return $this->hasMany(UserCar::class, 'user_id');
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(Review::class, 'user_id', 'id');
    }

    public function packages(): HasMany
    {
        return $this->hasMany(UserPackage::class, 'user_id');
    }

    public function washing(): HasOne
    {
        return $this->hasOne(CarWash::class, 'manager_id');
    }

    public function transactions(): HasMany
    {
        return $this->hasMany(Transaction::class, 'user_id');
    }

    public function getReferralCode()
    {
        return route('referral.link', $this->ref_code);
    }

    public function vouchers(): BelongsToMany
    {
        return $this->belongsToMany(Voucher::class, 'user_vouchers')
            ->with('category')
            ->withPivot('code')
            ->wherePivotNull('used_at');
    }

    public function pushTokens(): HasMany
    {
        return $this->hasMany(UserPushToken::class, 'user_id');
    }

    public function setPhoneAttribute($value): void
    {
        if ($value === null || $value === '') {
            $this->attributes['phone'] = $value;

            return;
        }

        $deleted = is_string($value) && str_ends_with($value, '-del');
        $base = $deleted ? substr($value, 0, -4) : (string) $value;
        $normalized = Phone::normalize($base);
        $stored = $normalized ?? (Phone::digits($base) ?: $base);

        $this->attributes['phone'] = $deleted ? $stored.'-del' : $stored;
    }

    public function displayName(): string
    {
        $name = trim(implode(' ', array_filter([$this->surname, $this->name])));

        return $name !== '' ? $name : (string) $this->phone;
    }

    public function titleName(): string
    {
        $name = trim(implode(' ', array_filter(
            [$this->name, $this->surname],
            fn ($part) => trim((string) $part) !== ''
        )));

        if ($name !== '') {
            return $name;
        }

        return Phone::format($this->phone);
    }

    public function pickerLabel(): string
    {
        $name = trim(implode(' ', array_filter(
            [$this->name, $this->surname],
            fn ($part) => trim((string) $part) !== ''
        )));
        $contact = trim((string) $this->email);
        if ($contact === '') {
            $contact = Phone::format($this->phone);
        }
        if ($name === '') {
            return $contact !== '' ? $contact : '#'.$this->id;
        }
        if ($contact === '' || $contact === $name) {
            return $name;
        }

        return $name.' ('.$contact.')';
    }

    /** A setting (PUSH_BOOKINGS, PUSH_RENEWALS) the user can switch off; null for pushes always sent. */
    public const PUSH_BOOKINGS = 'enable_push_wash_appointment';

    public const PUSH_RENEWALS = 'enable_push_renewal_subscription';

    /**
     * Best effort: a push follows work already saved (a wash, a booking change), so a queue that can't take
     * the job is logged and never turns that saved work into an error answer.
     */
    public function sendPush($title = [], $body = [], $url = 'https://autopass.ge/messages', ?string $setting = null): void
    {
        if ($setting !== null && $this->getAttribute($setting) === false) {
            return;
        }
        try {
            // Every phone the account is signed in on (owner's rule, 2026-11-04): one job sends to all of them.
            $devices = $this->pushTokens()->where('kind', UserPushToken::KIND_APNS)->pluck('push_id')->all();
            if ($devices !== []) {
                SendPush::dispatch($devices, $title, $body, $url ? ['url' => $url] : null, (int) $this->id);
            }
        } catch (Throwable $e) {
            report($e);
        }
    }

    public function verificationCodes(): HasMany
    {
        return $this->hasMany(VerificationCode::class, 'user_id');
    }

    protected static function booted(): void
    {
        // Spending real points first can never leave more sandbox points than points overall.
        static::saving(function (User $user) {
            if ((int) $user->test_points > max(0, (int) $user->points)) {
                $user->test_points = max(0, (int) $user->points);
            }
            // A password someone chose (the driver in the app, an admin in the panel) marks the account as having
            // one. A save that sets password_set_at itself (the random password of an SMS-code sign-up) decides.
            if ($user->isDirty('password') && ! array_key_exists('password_set_at', $user->getDirty())) {
                $user->password_set_at = now();
            }
        });
    }

    /** Whether this account has a password of its own, for the app's profile (2026-12-26). */
    public function getHasPasswordAttribute(): bool
    {
        return $this->password_set_at !== null;
    }

    /** Points that came from real payments/bonuses (sandbox top-ups excluded). */
    public function realPoints(): int
    {
        return max(0, (int) $this->points - (int) $this->test_points);
    }
}
