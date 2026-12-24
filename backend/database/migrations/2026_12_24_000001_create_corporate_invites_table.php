<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Owner's ask 2026-12-24: the admin can invite a corporate client by e-mail. The company opens the link,
     * fills in its details and password, and its account is active at once. Only the token's sha256 is kept.
     */
    public function up(): void
    {
        Schema::create('corporate_invites', function (Blueprint $table) {
            $table->id();
            $table->string('email', 160);
            $table->string('company_name', 200)->nullable();
            $table->string('token_hash', 64)->unique();
            $table->timestamp('expires_at');
            $table->timestamp('sent_at')->nullable();
            $table->timestamp('used_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->foreignId('corporate_client_id')->nullable()->constrained('corporate_clients')->nullOnDelete();
            $table->foreignId('invited_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->index('email');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('corporate_invites');
    }
};
