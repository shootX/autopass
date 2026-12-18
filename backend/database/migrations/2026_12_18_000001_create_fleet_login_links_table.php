<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * One-time sign-in links sent in a company's invite SMS (autopass.ge/i/<token>). Only a hash of the
     * token is kept. A link works once, for the car's driver phone at the time it was sent, until it expires.
     */
    public function up(): void
    {
        Schema::create('fleet_login_links', function (Blueprint $table) {
            $table->id();
            $table->foreignId('fleet_car_id')->constrained('fleet_cars')->cascadeOnDelete();
            $table->string('phone', 20);
            $table->string('token_hash', 64)->unique();
            $table->timestamp('expires_at');
            $table->timestamp('used_at')->nullable();
            $table->timestamps();
            $table->index(['fleet_car_id', 'used_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('fleet_login_links');
    }
};
