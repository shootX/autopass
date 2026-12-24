<?php

namespace App\Services;

use App\Mail\CorporateInviteMail;
use App\Models\CorporateClient;
use App\Models\CorporateInvite;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;

/**
 * Company self-registration by e-mail invitation (owner's ask 2026-12-24). Only for corporate clients:
 * the admin invites an address, the company fills in its requisites and password, the account is active at once.
 */
class CorporateInvites
{
    public static function days(): int
    {
        return max(1, (int) config('security.corporate_invite_days'));
    }

    /** Link of the registration page: on APP_URL (autopass.ge), since the admin host can sit behind an access wall. */
    public static function url(string $token): string
    {
        return rtrim((string) config('app.url'), '/').route('partner.register', ['token' => $token], false);
    }

    /** Makes (or renews) the invite of an address and e-mails it. A mail failure leaves nothing behind. */
    public static function send(string $email, ?string $companyName, ?int $adminId): CorporateInvite
    {
        $email = Str::lower(trim($email));

        return DB::transaction(function () use ($email, $companyName, $adminId) {
            // One live link per address: an older open invite stops working.
            CorporateInvite::query()->where('email', $email)->whereNull('used_at')->whereNull('cancelled_at')
                ->update(['cancelled_at' => now()]);

            $invite = new CorporateInvite(['email' => $email, 'company_name' => $companyName ?: null]);
            $invite->invited_by = $adminId;
            self::mail($invite);

            return $invite;
        });
    }

    /** A new link (the old one stops working) and a new full term. */
    public static function resend(CorporateInvite $invite): void
    {
        DB::transaction(function () use ($invite) {
            $invite->cancelled_at = null;
            self::mail($invite);
        });
    }

    public static function cancel(CorporateInvite $invite): void
    {
        $invite->forceFill(['cancelled_at' => now()])->save();
    }

    /** Creates the active company from the invite; null when the link was used or cancelled meanwhile. */
    public static function register(CorporateInvite $invite, array $data, string $password): ?CorporateClient
    {
        return DB::transaction(function () use ($invite, $data, $password) {
            $locked = CorporateInvite::query()->whereKey($invite->id)->lockForUpdate()->first();
            if (! $locked || ! $locked->isOpen()) {
                return null;
            }

            $data['email'] = $locked->email;
            $data['username'] = $data['identification_code'];
            $data['password'] = $password;
            $data['credentials_custom'] = true;
            $data['password_must_change'] = false;
            $data['temp_password_expires_at'] = null;
            $data['session_version'] = 1;
            $data['ban'] = false;
            $data['api_token'] = CorporateClient::makeToken();
            $client = CorporateClient::query()->forceCreate($data);

            $locked->forceFill(['used_at' => now(), 'corporate_client_id' => $client->id])->save();

            return $client;
        });
    }

    private static function mail(CorporateInvite $invite): void
    {
        $token = Str::random(48);
        $invite->token_hash = CorporateInvite::hashToken($token);
        $invite->expires_at = now()->addDays(self::days());
        $invite->sent_at = now();
        $invite->save();

        Mail::to($invite->email)->send(new CorporateInviteMail($invite->company_name, self::url($token), self::days()));
    }
}
