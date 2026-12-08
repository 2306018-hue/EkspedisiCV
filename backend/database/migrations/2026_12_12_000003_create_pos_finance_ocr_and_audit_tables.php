<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('store_visits', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('store_id')->constrained('stores');
            $table->enum('visit_mode', ['new_sale', 'pay_receivable', 'bs_return_only']);
            $table->enum('entry_method', ['qr_scan', 'manual_code']);
            $table->string('manual_code_reason')->nullable();
            $table->string('arrears_override_reason')->nullable();
            $table->timestamp('started_at');
            $table->timestamp('ended_at')->nullable();
            $table->foreignId('created_by')->constrained('users');
        });

        Schema::create('invoices', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('store_id')->constrained('stores');
            $table->foreignId('visit_id')->constrained('store_visits');
            $table->string('invoice_no', 60)->unique();
            $table->bigInteger('gross_total');
            $table->bigInteger('bs_deduction_total')->default(0);
            $table->bigInteger('deposit_used')->default(0);
            $table->bigInteger('net_payable');
            $table->bigInteger('paid_amount')->default(0);
            $table->bigInteger('cash_received')->default(0);
            $table->bigInteger('change_amount')->default(0);
            $table->enum('payment_status', ['paid', 'partial', 'unpaid'])->default('unpaid');
            $table->date('due_date')->nullable();
            $table->boolean('is_revised')->default(false);
            $table->timestamp('printed_at')->nullable();
            $table->foreignId('created_by')->constrained('users');
            $table->timestamps();
            $table->index(['trip_id', 'store_id'], 'idx_invoices_trip_store');
        });

        Schema::create('invoice_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('invoice_id')->constrained('invoices')->cascadeOnDelete();
            $table->foreignId('product_id')->constrained('products');
            $table->unsignedInteger('qty_bal')->default(0);
            $table->unsignedInteger('qty_pak_remainder')->default(0);
            $table->unsignedInteger('qty_pak_total');
            $table->bigInteger('sell_price_pak');
            $table->bigInteger('subtotal');
        });

        Schema::create('invoice_item_allocations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('invoice_item_id')->constrained('invoice_items')->cascadeOnDelete();
            $table->foreignId('vehicle_id')->constrained('vehicles');
            $table->unsignedInteger('qty_pak');
            $table->bigInteger('unit_cost_pak')->nullable();
        });

        Schema::create('bs_returns', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('store_id')->constrained('stores');
            $table->foreignId('visit_id')->constrained('store_visits');
            $table->foreignId('invoice_id')->nullable()->constrained('invoices');
            $table->bigInteger('total_bs_value');
            $table->bigInteger('deducted_to_invoice')->default(0);
            $table->bigInteger('excess_to_deposit')->default(0);
            $table->foreignId('created_by')->constrained('users');
            $table->timestamp('created_at');
        });

        Schema::create('bs_return_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('bs_return_id')->constrained('bs_returns')->cascadeOnDelete();
            $table->foreignId('bs_category_id')->constrained('bs_categories');
            $table->foreignId('product_id')->nullable()->constrained('products');
            $table->foreignId('warehouse_id')->nullable()->constrained('warehouses');
            $table->unsignedInteger('qty_pak');
            $table->bigInteger('unit_value');
            $table->bigInteger('subtotal_value');
            $table->string('notes')->nullable();
        });

        Schema::create('store_deposit_mutations', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('store_id')->constrained('stores');
            $table->foreignId('trip_id')->constrained('trips');
            $table->enum('direction', ['credit', 'debit']);
            $table->bigInteger('amount');
            $table->string('reference_type', 60);
            $table->unsignedBigInteger('reference_id');
            $table->timestamp('created_at');
        });

        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('store_id')->constrained('stores');
            $table->foreignId('visit_id')->nullable()->constrained('store_visits');
            $table->foreignId('invoice_id')->nullable()->constrained('invoices');
            $table->enum('method', ['cash', 'bank_transfer']);
            $table->enum('payment_scope', ['new_invoice', 'old_receivable']);
            $table->bigInteger('amount');
            $table->bigInteger('cash_received')->default(0);
            $table->bigInteger('change_amount')->default(0);
            $table->enum('validation_status', ['confirmed', 'pending', 'rejected'])->default('confirmed');
            $table->foreignId('created_by')->constrained('users');
            $table->timestamps();
            $table->index(['trip_id', 'store_id'], 'idx_payments_trip_store');
        });

        Schema::create('trip_expenses', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->string('category', 80);
            $table->string('description');
            $table->bigInteger('amount');
            $table->foreignId('created_by')->constrained('users');
            $table->timestamp('created_at');
        });

        Schema::create('audit_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('actor_id')->constrained('users');
            $table->string('action', 80);
            $table->string('target_type', 80);
            $table->unsignedBigInteger('target_id');
            $table->text('reason');
            $table->json('before_json')->nullable();
            $table->json('after_json')->nullable();
            $table->string('device_id', 100);
            $table->timestamp('created_at');
        });

        Schema::create('product_aliases', function (Blueprint $table) {
            $table->id();
            $table->foreignId('warehouse_id')->constrained('warehouses')->cascadeOnDelete();
            $table->string('raw_alias');
            $table->string('normalized_alias');
            $table->foreignId('product_id')->constrained('products')->cascadeOnDelete();
            $table->timestamp('created_at');
            $table->unique(['warehouse_id', 'normalized_alias'], 'idx_product_aliases_lookup');
        });

        Schema::create('ocr_drafts', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->constrained('trips');
            $table->foreignId('warehouse_id')->constrained('warehouses');
            $table->string('invoice_no', 80)->nullable();
            $table->string('photo_path')->nullable();
            $table->longText('raw_ocr_text');
            $table->json('items_json');
            $table->enum('status', ['draft', 'finalized'])->default('draft');
            $table->foreignId('created_by')->constrained('users');
            $table->timestamps();
        });

        Schema::create('trip_closings', function (Blueprint $table) {
            $table->id();
            $table->char('client_uuid', 36)->unique();
            $table->foreignId('trip_id')->unique()->constrained('trips');
            $table->bigInteger('opening_cash')->default(0);
            $table->bigInteger('cash_new_invoices')->default(0);
            $table->bigInteger('cash_old_receivables')->default(0);
            $table->bigInteger('total_expenses')->default(0);
            $table->bigInteger('kas_wajib_setor')->default(0);
            $table->bigInteger('gross_revenue')->default(0);
            $table->bigInteger('total_hpp')->default(0);
            $table->bigInteger('gross_profit')->default(0);
            $table->bigInteger('bs_variance_total')->default(0);
            $table->bigInteger('crew_commission')->default(0);
            $table->bigInteger('net_profit')->default(0);
            $table->text('reconciliation_note')->nullable();
            $table->json('bs_recap_json');
            $table->foreignId('closed_by')->constrained('users');
            $table->timestamp('closed_at');
        });

        Schema::create('idempotency_keys', function (Blueprint $table) {
            $table->char('client_uuid', 36)->primary();
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('device_id', 100)->nullable();
            $table->string('endpoint');
            $table->string('http_method', 10);
            $table->unsignedSmallInteger('response_code');
            $table->json('response_body_json');
            $table->timestamp('created_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('idempotency_keys');
        Schema::dropIfExists('trip_closings');
        Schema::dropIfExists('ocr_drafts');
        Schema::dropIfExists('product_aliases');
        Schema::dropIfExists('audit_logs');
        Schema::dropIfExists('trip_expenses');
        Schema::dropIfExists('payments');
        Schema::dropIfExists('store_deposit_mutations');
        Schema::dropIfExists('bs_return_items');
        Schema::dropIfExists('bs_returns');
        Schema::dropIfExists('invoice_item_allocations');
        Schema::dropIfExists('invoice_items');
        Schema::dropIfExists('invoices');
        Schema::dropIfExists('store_visits');
    }
};
