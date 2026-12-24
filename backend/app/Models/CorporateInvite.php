<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** An e-mail invitation for a company to register itself in the company panel. */
class CorporateInvite extends Model
{
    public const STATUS_OPEN = 'open';

    public const STATUS_USED = 'used';

    public const STATUS_EXPIRED = 'expired';

    public const STATUS_CANCELLED = 'cancelled';

    protected $fillable = ['email', 'company_name'];
    // token_hash, expires_at, sent_at, used_at, cancelled_at, corporate_client_id and invited_by: server code only.

    protected $hidden = ['token_hash'];

    protected $casts = [
        'expires_at' => 'datetime',
        'sent_at' => 'datetime',
        'used_at' => 'datetime',
        'cancelled_at' => 'datetime',
    ];

    public function client(): BelongsTo
    {
        return $this->belongsTo(CorporateClient::class, 'corporate_client_id');
    }

    public function status(): string
    {
        return match (true) {
            $this->used_at !== null => self::STATUS_USED,
            $this->cancelled_at !== null => self::STATUS_CANCELLED,
            $this->expires_at->isPast() => self::STATUS_EXPIRED,
            default => self::STATUS_OPEN,
        };
    }

    public function isOpen(): bool
    {
        return $this->status() === self::STATUS_OPEN;
    }

    public static function hashToken(string $plain): string
    {
        return hash('sha256', $plain);
    }

    /** The open invite behind a link, or null for an unknown, used, cancelled or expired one. */
    public static function findOpen(string $plain): ?self
    {
        $invite = self::query()->where('token_hash', self::hashToken($plain))->first();

        return $invite?->isOpen() ? $invite : null;
    }
}
