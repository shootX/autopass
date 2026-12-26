<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Optional password sign-in next to the SMS code (2026-12-26). Drivers who first came in by SMS code got a random
 * password they never saw; password_set_at tells the app whether this account has a password of its own, so the
 * profile says "Set a password" or "Change password". It never decides whether a password login is accepted.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->timestamp('password_set_at')->nullable();
        });

        // Accounts from before the SMS-code sign-in went live (2026-12-18 ~19:20 UTC) chose their password,
        // and so did managers and admins (set in the admin panel). Passwords retired as known defaults stay unset.
        DB::table('users')
            ->where('password_reset_required', false)
            ->where(fn ($query) => $query->where('created_at', '<', '2026-12-18 19:00:00')->orWhereIn('role', [1, 2]))
            ->update(['password_set_at' => DB::raw('COALESCE(updated_at, created_at, CURRENT_TIMESTAMP)')]);
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn('password_set_at');
        });
    }
};
