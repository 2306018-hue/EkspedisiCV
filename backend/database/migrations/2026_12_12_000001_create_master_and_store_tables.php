<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('warehouses', function (Blueprint $table) {
            $table->id();
            $table->string('code', 50)->unique();
            $table->string('name');
            $table->text('address')->nullable();
            $table->string('phone', 50)->nullable();
            $table->bigInteger('payable_balance')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('products', function (Blueprint $table) {
            $table->id();
            $table->foreignId('warehouse_id')->nullable()->constrained('warehouses')->nullOnDelete();
            $table->string('code', 50)->unique();
            $table->string('name');
            $table->unsignedInteger('pak_per_bal');
            $table->unsignedInteger('pak_per_dus')->nullable();
            $table->bigInteger('default_modal_pak')->nullable();
            $table->bigInteger('default_sell_price_pak');
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('bs_categories', function (Blueprint $table) {
            $table->id();
            $table->string('code', 50)->unique();
            $table->string('name');
            $table->foreignId('default_warehouse_id')->nullable()->constrained('warehouses')->nullOnDelete();
            $table->bigInteger('deduction_value')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('vehicles', function (Blueprint $table) {
            $table->id();
            $table->string('code', 50)->unique();
            $table->string('name');
            $table->string('plate_number', 50)->nullable()->unique();
            $table->string('vehicle_type', 80)->default('Box');
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('stores', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->string('code', 50)->unique();
            $table->string('qr_token', 100)->unique();
            $table->string('name');
            $table->string('owner_name')->nullable();
            $table->string('phone', 50)->nullable();
            $table->text('address')->nullable();
            $table->bigInteger('deposit_balance')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('store_product_prices', function (Blueprint $table) {
            $table->id();
            $table->foreignId('store_id')->constrained('stores')->cascadeOnDelete();
            $table->foreignId('product_id')->constrained('products')->cascadeOnDelete();
            $table->bigInteger('sell_price_pak');
            $table->timestamps();
            $table->unique(['store_id', 'product_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('store_product_prices');
        Schema::dropIfExists('stores');
        Schema::dropIfExists('vehicles');
        Schema::dropIfExists('bs_categories');
        Schema::dropIfExists('products');
        Schema::dropIfExists('warehouses');
    }
};
