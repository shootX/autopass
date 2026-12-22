<?php

namespace App\Services\Points;

use App\Models\TbcPayment;
use App\Models\Transaction;
use App\Models\User;
use App\Support\AppSettings;

/** The inviter gets the admin's percent of a friend's paid package back as points (at the point's price). */
class ReferralReward
{
    public static function forPayment(TbcPayment $payment): int
    {
        $percent = max(0, min(100, (int) AppSettings::get('referral_percent')));
        if ($percent === 0 || $payment->referral_paid || $payment->type !== 'package') {
            return 0;
        }

        $friend = User::query()->find($payment->user_id);
        $inviter = $friend?->referral_id ? User::query()->lockForUpdate()->find($friend->referral_id) : null;
        if (! $inviter || $inviter->ban) {
            return 0;
        }

        // In whole tetri, so 5 GEL x 6% at 0.10 is 3 points, not 2.999... -> 2.
        $paidCents = (int) round((float) $payment->amount * 100);
        $unitCents = max(1, (int) round(PointsPricing::unitPrice() * 100));
        $points = intdiv($paidCents * $percent, 100 * $unitCents);
        $payment->forceFill(['referral_paid' => true])->save();
        if ($points < 1) {
            return 0;
        }

        $inviter->points += $points;
        $inviter->save();
        Transaction::create([
            'user_id' => $inviter->id,
            'amount' => $points,
            'type' => 'income',
            'system' => 'Referral',
            'status' => true,
            'comment' => 'Referral #'.$friend->id,
        ]);

        return $points;
    }
}
