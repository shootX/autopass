<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * What a company sends about a car besides the car itself (owner's rule, 2026-12-22): the driver's name (needed
     * for new cars, cars added before stay without one), an optional insurance contract number and the company's own
     * id of the car. pending_package_id: the discount package named while the body type still waits for confirmation.
     */
    public function up(): void
    {
        Schema::table('fleet_cars', function (Blueprint $table) {
            $table->string('driver_name', 64)->nullable();
            $table->string('driver_surname', 64)->nullable();
            $table->string('insurance_contract', 64)->nullable();
            $table->string('external_id', 64)->nullable();
            $table->foreignId('pending_package_id')->nullable()->constrained('corporate_packages')->nullOnDelete();
            $table->unique(['corporate_client_id', 'external_id']);
        });
    }

    public function down(): void
    {
        Schema::table('fleet_cars', function (Blueprint $table) {
            $table->dropUnique(['corporate_client_id', 'external_id']);
            $table->dropConstrainedForeignId('pending_package_id');
            $table->dropColumn(['driver_name', 'driver_surname', 'insurance_contract', 'external_id']);
        });
    }
};
