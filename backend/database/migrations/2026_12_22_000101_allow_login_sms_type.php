<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * The SMS-code sign-in (2026-12-18) stores its codes in sms_temps with type "login", but the column was created
 * as enum(verify, reset, change, change_password, use_voucher). On PostgreSQL that enum is a CHECK constraint, so
 * every POST /api/auth/code failed with a check violation (500) and no SMS went out. SQLite (the fast test run)
 * had already lost the check when an earlier migration rebuilt the table, which is why tests did not see it.
 */
return new class extends Migration
{
    private const OLD = ['verify', 'reset', 'change', 'change_password', 'use_voucher'];

    public function up(): void
    {
        $this->allow([...self::OLD, 'login']);
    }

    public function down(): void
    {
        DB::table('sms_temps')->where('type', 'login')->delete();
        $this->allow(self::OLD);
    }

    /** @param  list<string>  $types */
    private function allow(array $types): void
    {
        $list = implode(', ', array_map(fn (string $type) => "'".$type."'", $types));

        match (DB::getDriverName()) {
            'pgsql' => DB::statement(
                'ALTER TABLE sms_temps DROP CONSTRAINT IF EXISTS sms_temps_type_check, '
                ."ADD CONSTRAINT sms_temps_type_check CHECK (type::text IN ($list))"
            ),
            'mysql', 'mariadb' => DB::statement("ALTER TABLE sms_temps MODIFY type ENUM($list) NOT NULL"),
            default => null, // SQLite keeps no check on this column any more
        };
    }
};
