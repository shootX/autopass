<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * Phone::matchStored looks a number up by its digits (regexp_replace(phone, '\D', '', 'g')) when the typed form
 * isn't the stored one. Without an index that read every user on each sign-in of an unknown number (2026-12-29).
 * Postgres only; the expression must stay exactly the one in Phone::matchStored.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (DB::getDriverName() !== 'pgsql') {
            return;
        }
        DB::statement("CREATE INDEX IF NOT EXISTS users_phone_digits_index ON users ((regexp_replace(phone, '\\D', '', 'g')))");
    }

    public function down(): void
    {
        if (DB::getDriverName() !== 'pgsql') {
            return;
        }
        DB::statement('DROP INDEX IF EXISTS users_phone_digits_index');
    }
};
