<?php

namespace App\Models;

use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Str;

class CorporateClient extends Model
{
    public const TEST_PREFIX = 'test_';

    protected $fillable = [
        'name',
        'legal_form',
        'identification_code',
        'legal_address',
        'actual_address',
        'bank_name',
        'bank_code',
        'bank_account',
        'contact',
        'phone',
        'email',
        'website',
        'vat_payer',
        'note',
    ];
    // username, password, credentials_custom, api_token, password_must_change, temp_password_expires_at,
    // session_version, credentials_retired_at and ban are set explicitly by server code only;
    // washes_balance by CorporateWashes only.

    protected $hidden = [
        'password',
        'api_token_hash',
        'api_token_encrypted',
        'api_test_token_hash',
        'api_test_token_encrypted',
    ];

    protected $casts = [
        'api_token_used_at' => 'datetime',
        'vat_payer' => 'boolean',
        'credentials_custom' => 'boolean',
        'password' => 'hashed',
        'password_must_change' => 'boolean',
        'temp_password_expires_at' => 'datetime',
        'credentials_retired_at' => 'datetime',
        'washes_balance' => 'integer',
    ];

    public function cars(): HasMany
    {
        return $this->hasMany(FleetCar::class);
    }

    public function packages(): HasMany
    {
        return $this->hasMany(CorporatePackage::class);
    }

    /** The active discount packages; the company picks one of them for each discount car. */
    public function discountPackages(): HasMany
    {
        return $this->hasMany(CorporatePackage::class)
            ->where('type', CorporatePackage::TYPE_DISCOUNT)
            ->where('is_active', true)
            ->orderBy('title');
    }

    public function washes(): HasMany
    {
        return $this->hasMany(CorporateWash::class);
    }

    public function invoices(): HasMany
    {
        return $this->hasMany(CorporateInvoice::class);
    }

    public function washMoves(): HasMany
    {
        return $this->hasMany(CorporateWashMove::class);
    }

    /** The washes per body type; washes_balance is their sum. */
    public function washPools(): HasMany
    {
        return $this->hasMany(CorporateWashPool::class);
    }

    public static function makeToken(): string
    {
        return Str::random(48);
    }

    /** True on the throwaway company of a sandbox request (CorporateSandbox): no SMS goes out for it. */
    public bool $sandbox = false;

    /** Plain key of a just-issued token; the database keeps its hash and an encrypted copy. */
    private ?string $plainApiToken = null;

    /** Assigning api_token stores its sha256, last 4 chars and an encrypted copy the company can read again. */
    public function setApiTokenAttribute(?string $plain): void
    {
        $this->plainApiToken = $plain;
        $this->attributes['api_token'] = null;
        $this->attributes['api_token_hash'] = $plain === null ? null : self::hashToken($plain);
        $this->attributes['api_token_last4'] = $plain === null ? null : substr($plain, -4);
        $this->attributes['api_token_encrypted'] = $plain === null ? null : Crypt::encryptString($plain);
    }

    public function getApiTokenAttribute(): ?string
    {
        return $this->plainApiToken;
    }

    /** The live key; null for a key issued before keys were kept readable, or encrypted with another APP_KEY. */
    public function readableToken(): ?string
    {
        return self::decrypt($this->api_token_encrypted);
    }

    /** The sandbox key, made the first time the company opens its keys. */
    public function testToken(): string
    {
        $plain = self::decrypt($this->api_test_token_encrypted);
        if ($plain === null) {
            $plain = self::TEST_PREFIX.self::makeToken();
            $this->forceFill(['api_test_token_hash' => self::hashToken($plain), 'api_test_token_encrypted' => Crypt::encryptString($plain)])->save();
        }

        return $plain;
    }

    private static function decrypt(?string $value): ?string
    {
        try {
            return $value === null ? null : Crypt::decryptString($value);
        } catch (DecryptException) {
            return null;
        }
    }

    public static function hashToken(string $plain): string
    {
        return hash('sha256', $plain);
    }

    public static function findByToken(string $plain): ?self
    {
        return self::query()->where('api_token_hash', self::hashToken($plain))->first();
    }

    public static function findByTestToken(string $plain): ?self
    {
        return str_starts_with($plain, self::TEST_PREFIX)
            ? self::query()->where('api_test_token_hash', self::hashToken($plain))->first()
            : null;
    }
}
