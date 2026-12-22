<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * The company reads its API key again after a code sent to its e-mail (owner's rule, 2026-12-22), so the key is
     * kept encrypted beside its hash. Keys issued before have only the hash: they work but can't be shown.
     * The test key opens the sandbox, where nothing is saved.
     */
    public function up(): void
    {
        Schema::table('corporate_clients', function (Blueprint $table) {
            $table->text('api_token_encrypted')->nullable();
            $table->string('api_test_token_hash', 64)->nullable()->unique();
            $table->text('api_test_token_encrypted')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('corporate_clients', function (Blueprint $table) {
            $table->dropUnique(['api_test_token_hash']);
            $table->dropColumn(['api_token_encrypted', 'api_test_token_hash', 'api_test_token_encrypted']);
        });
    }
};
