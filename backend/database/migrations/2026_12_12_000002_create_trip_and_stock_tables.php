<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('trips', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->string('trip_code', 60)->unique();
            $table->enum('status', ['prep', 'active', 'closed'])->default('prep');
            $table->bigInteger('opening_cash')->default(0);
            $table->string('primary_device_id', 100)->nullable();
            $table->timestamp('started_at')->nullable();
            $table->timestamp('closed_at')->nullable();
            $table->foreignId('created_by')->constrained('users');
            $table->timestamps();
        });

        Schema::create('trip_vehicles', function (Blueprint $table) {
            $table->id();
            $table->foreignId('trip_id')->constrained('trips')->cascadeOnDelete();
            $table->foreignId('vehicle_id')->constrained('vehicles');
            $table->unsignedInteger('deduction_priority');
            $table->unique(['trip_id', 'vehicle_id']);
        });

        Schema::create('warehouse_purchases', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('warehouse_id')->constrained('warehouses');
            $table->string('invoice_no', 80)->nullable();
            $table->enum('source_type', ['manual', 'ocr'])->default('manual');
            $table->string('photo_path')->nullable();
            $table->bigInteger('total_cost')->default(0);
            $table->bigInteger('paid_amount')->default(0);
            $table->enum('payment_status', ['paid', 'partial', 'unpaid'])->default('paid');
            $table->bigInteger('bs_origin_total')->default(0);
            $table->bigInteger('bs_credit_actual')->default(0);
            $table->bigInteger('bs_variance')->default(0);
            $table->timestamp('purchased_at');
            $table->foreignId('created_by')->constrained('users');
            $table->timestamps();
        });

        Schema::create('warehouse_purchase_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('purchase_id')->constrained('warehouse_purchases')->cascadeOnDelete();
            $table->foreignId('product_id')->constrained('products');
            $table->foreignId('vehicle_id')->constrained('vehicles');
            $table->unsignedInteger('qty_bal')->default(0);
            $table->unsignedInteger('qty_pak_remainder')->default(0);
            $table->unsignedInteger('qty_pak_total');
            $table->bigInteger('unit_cost_pak')->default(0);
            $table->bigInteger('subtotal_cost')->default(0);
        });

        Schema::create('stock_mutations', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('product_id')->constrained('products');
            $table->foreignId('vehicle_id')->constrained('vehicles');
            $table->enum('direction', ['in', 'out']);
            $table->enum('type', [
                'carry_over',
                'purchase_in',
                'transfer_in',
                'transfer_out',
                'sale_out',
                'revision_in',
                'revision_out',
                'transit_damage',
            ]);
            $table->unsignedInteger('qty_pak');
            $table->bigInteger('unit_cost_pak')->nullable();
            $table->string('reference_type', 60);
            $table->unsignedBigInteger('reference_id');
            $table->string('reason')->nullable();
            $table->foreignId('created_by')->constrained('users');
            $table->timestamp('created_at');
            $table->index(['trip_id', 'product_id', 'vehicle_id'], 'idx_stock_mutations_lookup');
        });

        Schema::create('stock_transfers', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('from_vehicle_id')->constrained('vehicles');
            $table->foreignId('to_vehicle_id')->constrained('vehicles');
            $table->foreignId('product_id')->constrained('products');
            $table->unsignedInteger('qty_pak');
            $table->bigInteger('unit_cost_pak')->nullable();
            $table->string('notes')->nullable();
            $table->foreignId('created_by')->constrained('users');
            $table->timestamp('created_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('stock_transfers');
        Schema::dropIfExists('stock_mutations');
        Schema::dropIfExists('warehouse_purchase_items');
        Schema::dropIfExists('warehouse_purchases');
        Schema::dropIfExists('trip_vehicles');
        Schema::dropIfExists('trips');
    }
};
