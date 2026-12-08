<?php

namespace App\Services;

use App\Exceptions\DomainRuleException;
use App\Models\AuditLog;
use App\Models\BsReturn;
use App\Models\BsReturnItem;
use App\Models\Invoice;
use App\Models\InvoiceItem;
use App\Models\InvoiceItemAllocation;
use App\Models\Payment;
use App\Models\StockMutation;
use App\Models\Store;
use App\Models\StoreDepositMutation;
use App\Models\StoreProductPrice;
use App\Models\StoreVisit;
use App\Models\TripVehicle;
use App\Models\User;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class PosService
{
    public function __construct(
        private readonly ClientUuidResolverService $resolver,
        private readonly StockLedgerService $stockLedger,
        private readonly MovingAverageCostService $hppService,
    ) {}

    public function syncOrCreateStore(array $data): Store
    {
        $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
        $existing = Store::where('client_uuid', $clientUuid)->first();
        if ($existing) {
            return $existing;
        }

        $code = $data['code'] ?? ('TOKO-'.strtoupper(Str::random(5)));
        $qrToken = $data['qr_token'] ?? ('MJ-'.$code.'-'.strtoupper(Str::random(4)));

        return Store::create([
            'client_uuid' => $clientUuid,
            'code' => $code,
            'qr_token' => $qrToken,
            'name' => (string) $data['name'],
            'owner_name' => $data['owner_name'] ?? null,
            'phone' => $data['phone'] ?? null,
            'address' => $data['address'] ?? null,
            'deposit_balance' => max(0, (int) ($data['deposit_balance'] ?? 0)),
            'is_active' => $data['is_active'] ?? true,
        ]);
    }

    public function createVisit(User $actor, array $data): StoreVisit
    {
        $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
        $existing = StoreVisit::where('client_uuid', $clientUuid)->first();
        if ($existing) {
            return $existing;
        }

        $trip = $this->resolver->resolveTrip(
            isset($data['trip_id']) ? (int) $data['trip_id'] : null,
            $data['trip_client_uuid'] ?? null
        );
        $store = $this->resolver->resolveStore(
            isset($data['store_id']) ? (int) $data['store_id'] : null,
            $data['store_client_uuid'] ?? null
        );

        $entryMethod = ($data['entry_method'] ?? 'qr_scan') === 'manual_code' ? 'manual_code' : 'qr_scan';
        $manualReason = trim((string) ($data['manual_code_reason'] ?? ''));
        if ($entryMethod === 'manual_code' && $manualReason === '') {
            throw new DomainRuleException('Alasan input kode toko manual wajib diisi.', 422, 'MANUAL_CODE_REASON_REQUIRED');
        }

        return StoreVisit::create([
            'client_uuid' => $clientUuid,
            'trip_id' => $trip->id,
            'store_id' => $store->id,
            'visit_mode' => $data['visit_mode'] ?? 'new_sale',
            'entry_method' => $entryMethod,
            'manual_code_reason' => $manualReason !== '' ? $manualReason : null,
            'arrears_override_reason' => $data['arrears_override_reason'] ?? null,
            'started_at' => $data['started_at'] ?? now(),
            'ended_at' => $data['ended_at'] ?? null,
            'created_by' => $actor->id,
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    public function getStoreCondition(Store $store): array
    {
        $today = Carbon::today()->toDateString();
        $invoices = Invoice::where('store_id', $store->id)
            ->whereIn('payment_status', ['unpaid', 'partial'])
            ->get();

        $overdueTotal = 0;
        $notDueTotal = 0;
        foreach ($invoices as $inv) {
            $remaining = max(0, (int) $inv->net_payable - (int) $inv->paid_amount);
            if ($remaining <= 0) {
                continue;
            }
            if ($inv->due_date !== null && $inv->due_date->toDateString() <= $today) {
                $overdueTotal += $remaining;
            } else {
                $notDueTotal += $remaining;
            }
        }

        $pendingTransfer = (int) Payment::where('store_id', $store->id)
            ->where('method', 'bank_transfer')
            ->where('validation_status', 'pending')
            ->sum('amount');

        return [
            'store_id' => $store->id,
            'deposit_balance' => (int) $store->deposit_balance,
            'overdue_receivable_total' => $overdueTotal,
            'not_due_receivable_total' => $notDueTotal,
            'pending_transfer_total' => $pendingTransfer,
            'has_overdue_arrears' => $overdueTotal > 0,
            'blocked_new_sale' => $overdueTotal > 0,
        ];
    }

    public function submitCheckout(User $actor, array $data, string $deviceId): Invoice
    {
        return DB::transaction(function () use ($actor, $data, $deviceId): Invoice {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = Invoice::with('items.allocations', 'store', 'payments')
                ->where('client_uuid', $clientUuid)
                ->first();
            if ($existing) {
                return $existing;
            }

            $trip = $this->resolver->resolveTrip(
                isset($data['trip_id']) ? (int) $data['trip_id'] : null,
                $data['trip_client_uuid'] ?? null,
                true
            );
            if ($trip->status !== 'active') {
                throw new DomainRuleException('Transaksi toko hanya bisa dibuat saat perjalanan berstatus Aktif.', 422, 'TRIP_NOT_ACTIVE');
            }

            $store = $this->resolver->resolveStore(
                isset($data['store_id']) ? (int) $data['store_id'] : null,
                $data['store_client_uuid'] ?? null,
                true
            );

            $condition = $this->getStoreCondition($store);
            $overrideReason = trim((string) ($data['arrears_override_reason'] ?? ''));
            if ($condition['has_overdue_arrears']) {
                if ($overrideReason === '') {
                    throw new DomainRuleException(
                        'Toko memiliki tunggakan jatuh tempo Rp'.number_format((int) $condition['overdue_receivable_total'], 0, ',', '.').'. Belanja baru diblokir.',
                        422,
                        'STORE_OVERDUE_BLOCKED'
                    );
                }
                if (! $actor->isBos()) {
                    throw new DomainRuleException(
                        'Hanya Bos yang dapat memberikan izin lanjut jual pada toko yang memiliki tunggakan jatuh tempo.',
                        403,
                        'ARREARS_OVERRIDE_BOS_ONLY'
                    );
                }
            }

            $visit = $this->resolver->resolveVisit(
                isset($data['visit_id']) ? (int) $data['visit_id'] : null,
                $data['visit_client_uuid'] ?? null
            );
            if (! $visit) {
                $entryMethod = ($data['entry_method'] ?? 'qr_scan') === 'manual_code' ? 'manual_code' : 'qr_scan';
                $manualReason = trim((string) ($data['manual_code_reason'] ?? ''));
                if ($entryMethod === 'manual_code' && $manualReason === '') {
                    throw new DomainRuleException('Alasan ketik kode toko manual wajib diisi.', 422, 'MANUAL_CODE_REASON_REQUIRED');
                }
                $visit = StoreVisit::create([
                    'client_uuid' => $data['visit_client_uuid'] ?? (string) Str::uuid(),
                    'trip_id' => $trip->id,
                    'store_id' => $store->id,
                    'visit_mode' => 'new_sale',
                    'entry_method' => $entryMethod,
                    'manual_code_reason' => $manualReason !== '' ? $manualReason : null,
                    'arrears_override_reason' => $overrideReason !== '' ? $overrideReason : null,
                    'started_at' => $data['started_at'] ?? now(),
                    'ended_at' => now(),
                    'created_by' => $actor->id,
                ]);
            } else {
                $visit->update(['ended_at' => $data['ended_at'] ?? now()]);
            }

            if ($condition['has_overdue_arrears'] && $overrideReason !== '') {
                AuditLog::create([
                    'actor_id' => $actor->id,
                    'action' => 'arrears_override',
                    'target_type' => 'stores',
                    'target_id' => $store->id,
                    'reason' => $overrideReason,
                    'after_json' => ['overdue_total' => $condition['overdue_receivable_total']],
                    'device_id' => $deviceId,
                    'created_at' => now(),
                ]);
            }

            $cartItems = $data['items'] ?? [];
            if (count($cartItems) === 0) {
                throw new DomainRuleException('Keranjang belanja tidak boleh kosong.', 422, 'EMPTY_CART');
            }

            $orderedVehicleIds = TripVehicle::where('trip_id', $trip->id)
                ->orderBy('deduction_priority')
                ->pluck('vehicle_id')
                ->map(fn ($v) => (int) $v)
                ->all();

            $grossTotal = 0;
            $preparedItems = [];

            foreach ($cartItems as $line) {
                $product = $this->resolver->resolveProduct(
                    isset($line['product_id']) ? (int) $line['product_id'] : null,
                    $line['product_code'] ?? null
                );

                $qtyBal = (int) ($line['qty_bal'] ?? 0);
                $qtyPakRem = (int) ($line['qty_pak_remainder'] ?? 0);
                if ($qtyBal < 0 || $qtyPakRem < 0) {
                    throw new DomainRuleException('Jumlah barang tidak boleh bernilai negatif.', 422, 'NEGATIVE_QTY');
                }
                $qtyPakTotal = isset($line['qty_pak_total'])
                    ? (int) $line['qty_pak_total']
                    : (($qtyBal * (int) $product->pak_per_bal) + $qtyPakRem);
                if ($qtyPakTotal <= 0) {
                    throw new DomainRuleException("Jumlah pesanan {$product->name} harus lebih dari 0 Pak.", 422, 'INVALID_QTY');
                }

                $specialPrice = StoreProductPrice::where('store_id', $store->id)
                    ->where('product_id', $product->id)
                    ->value('sell_price_pak');

                $sellPricePak = isset($line['sell_price_pak'])
                    ? max(0, (int) $line['sell_price_pak'])
                    : (int) ($specialPrice ?? $product->default_sell_price_pak);

                $subtotal = $qtyPakTotal * $sellPricePak;
                $grossTotal += $subtotal;

                // Allocate sequentially across convoy vehicles following Bos deduction priority
                $remainingToDeduct = $qtyPakTotal;
                $allocations = [];
                $availableFleet = 0;
                foreach ($orderedVehicleIds as $vid) {
                    $bal = max(0, $this->stockLedger->getVehicleStock($trip->id, $product->id, $vid, true));
                    $availableFleet += $bal;
                    if ($remainingToDeduct > 0 && $bal > 0) {
                        $take = min($bal, $remainingToDeduct);
                        $hpp = $this->hppService->getLatestUnitCostPak($trip->id, $product->id, $vid);
                        $allocations[] = [
                            'vehicle_id' => $vid,
                            'qty_pak' => $take,
                            'unit_cost_pak' => $hpp,
                        ];
                        $remainingToDeduct -= $take;
                    }
                }

                if ($remainingToDeduct > 0) {
                    throw new DomainRuleException(
                        "Stok armada {$product->name} hanya tersedia {$availableFleet} Pak, tidak cukup untuk pesanan {$qtyPakTotal} Pak.",
                        422,
                        'INSUFFICIENT_FLEET_STOCK',
                        ['items' => ["Stok {$product->name} tidak mencukupi ({$availableFleet} Pak tersedia)."]]
                    );
                }

                $preparedItems[] = [
                    'product_id' => $product->id,
                    'qty_bal' => $qtyBal,
                    'qty_pak_remainder' => $qtyPakRem,
                    'qty_pak_total' => $qtyPakTotal,
                    'sell_price_pak' => $sellPricePak,
                    'subtotal' => $subtotal,
                    'allocations' => $allocations,
                ];
            }

            // Optional BS Return lines
            $bsItemsInput = $data['bs_items'] ?? [];
            $totalBsValue = 0;
            $preparedBsItems = [];
            foreach ($bsItemsInput as $bs) {
                $cat = $this->resolver->resolveBsCategory(
                    isset($bs['bs_category_id']) ? (int) $bs['bs_category_id'] : null,
                    $bs['bs_category_code'] ?? null
                );
                $qtyPak = (int) ($bs['qty_pak'] ?? 0);
                if ($qtyPak <= 0) {
                    throw new DomainRuleException('Jumlah barang retur BS harus lebih dari 0 Pak.', 422, 'INVALID_BS_QTY');
                }
                $unitValue = isset($bs['unit_value']) ? max(0, (int) $bs['unit_value']) : (int) $cat->deduction_value;
                $subVal = $qtyPak * $unitValue;
                $totalBsValue += $subVal;

                $productId = null;
                if (! empty($bs['product_id']) || ! empty($bs['product_code'])) {
                    $productId = $this->resolver->resolveProduct(
                        isset($bs['product_id']) ? (int) $bs['product_id'] : null,
                        $bs['product_code'] ?? null
                    )->id;
                }
                $warehouseId = null;
                if (! empty($bs['warehouse_id']) || ! empty($bs['warehouse_code'])) {
                    $warehouseId = $this->resolver->resolveWarehouse(
                        isset($bs['warehouse_id']) ? (int) $bs['warehouse_id'] : null,
                        $bs['warehouse_code'] ?? null
                    )->id;
                } else {
                    $warehouseId = $cat->default_warehouse_id;
                }

                $preparedBsItems[] = [
                    'bs_category_id' => $cat->id,
                    'product_id' => $productId,
                    'warehouse_id' => $warehouseId,
                    'qty_pak' => $qtyPak,
                    'unit_value' => $unitValue,
                    'subtotal_value' => $subVal,
                    'notes' => $bs['notes'] ?? null,
                ];
            }

            $deductedToInvoice = min($totalBsValue, $grossTotal);
            $excessToDeposit = max(0, $totalBsValue - $grossTotal);
            $afterBs = max(0, $grossTotal - $deductedToInvoice);

            $requestedDepositUse = max(0, (int) ($data['deposit_used'] ?? 0));
            if ($requestedDepositUse > (int) $store->deposit_balance) {
                throw new DomainRuleException('Pemakaian deposit melebihi saldo deposit toko yang tersedia.', 422, 'DEPOSIT_INSUFFICIENT');
            }
            $depositUsed = min($requestedDepositUse, $afterBs);
            $netPayable = max(0, $afterBs - $depositUsed);

            $paymentMethod = (string) ($data['payment_method'] ?? 'cash'); // cash | bank_transfer | unpaid
            $paidAmount = 0;
            $cashReceived = 0;
            $changeAmount = 0;
            $paymentStatus = 'unpaid';
            $dueDate = $data['due_date'] ?? null;

            if ($netPayable === 0) {
                $paymentStatus = 'paid';
            } elseif ($paymentMethod === 'cash') {
                $cashReceived = max(0, (int) ($data['cash_received'] ?? 0));
                $paidAmount = isset($data['paid_amount'])
                    ? min($netPayable, max(0, (int) $data['paid_amount']))
                    : min($netPayable, $cashReceived);
                $changeAmount = max(0, $cashReceived - $paidAmount);
                $paymentStatus = $paidAmount >= $netPayable ? 'paid' : ($paidAmount > 0 ? 'partial' : 'unpaid');
                if ($paymentStatus !== 'paid' && empty($dueDate)) {
                    throw new DomainRuleException('Pembayaran sebagian/hutang wajib menentukan tanggal jatuh tempo.', 422, 'DUE_DATE_REQUIRED');
                }
            } elseif ($paymentMethod === 'bank_transfer') {
                $paymentStatus = 'unpaid';
                if (empty($dueDate)) {
                    $dueDate = Carbon::today()->addDays(7)->toDateString();
                }
            } else {
                $paymentStatus = 'unpaid';
                if (empty($dueDate)) {
                    throw new DomainRuleException('Nota piutang wajib menentukan tanggal jatuh tempo.', 422, 'DUE_DATE_REQUIRED');
                }
            }

            $invoiceNo = $data['invoice_no'] ?? ('INV-'.now()->format('Ymd-His').'-'.strtoupper(Str::random(3)));

            $invoice = Invoice::create([
                'client_uuid' => $clientUuid,
                'trip_id' => $trip->id,
                'store_id' => $store->id,
                'visit_id' => $visit->id,
                'invoice_no' => $invoiceNo,
                'gross_total' => $grossTotal,
                'bs_deduction_total' => $deductedToInvoice,
                'deposit_used' => $depositUsed,
                'net_payable' => $netPayable,
                'paid_amount' => $paidAmount,
                'cash_received' => $cashReceived,
                'change_amount' => $changeAmount,
                'payment_status' => $paymentStatus,
                'due_date' => $dueDate,
                'is_revised' => false,
                'created_by' => $actor->id,
            ]);

            foreach ($preparedItems as $pi) {
                $invItem = InvoiceItem::create([
                    'invoice_id' => $invoice->id,
                    'product_id' => $pi['product_id'],
                    'qty_bal' => $pi['qty_bal'],
                    'qty_pak_remainder' => $pi['qty_pak_remainder'],
                    'qty_pak_total' => $pi['qty_pak_total'],
                    'sell_price_pak' => $pi['sell_price_pak'],
                    'subtotal' => $pi['subtotal'],
                ]);

                foreach ($pi['allocations'] as $alloc) {
                    InvoiceItemAllocation::create([
                        'invoice_item_id' => $invItem->id,
                        'vehicle_id' => $alloc['vehicle_id'],
                        'qty_pak' => $alloc['qty_pak'],
                        'unit_cost_pak' => $alloc['unit_cost_pak'],
                    ]);

                    StockMutation::create([
                        'client_uuid' => (string) Str::uuid(),
                        'trip_id' => $trip->id,
                        'product_id' => $pi['product_id'],
                        'vehicle_id' => $alloc['vehicle_id'],
                        'direction' => 'out',
                        'type' => 'sale_out',
                        'qty_pak' => $alloc['qty_pak'],
                        'unit_cost_pak' => $alloc['unit_cost_pak'],
                        'reference_type' => 'invoices',
                        'reference_id' => $invoice->id,
                        'reason' => "Penjualan {$invoice->invoice_no}",
                        'created_by' => $actor->id,
                        'created_at' => now(),
                    ]);
                }
            }

            if (count($preparedBsItems) > 0) {
                $bsReturn = BsReturn::create([
                    'client_uuid' => $data['bs_client_uuid'] ?? (string) Str::uuid(),
                    'trip_id' => $trip->id,
                    'store_id' => $store->id,
                    'visit_id' => $visit->id,
                    'invoice_id' => $invoice->id,
                    'total_bs_value' => $totalBsValue,
                    'deducted_to_invoice' => $deductedToInvoice,
                    'excess_to_deposit' => $excessToDeposit,
                    'created_by' => $actor->id,
                    'created_at' => now(),
                ]);
                foreach ($preparedBsItems as $bsItem) {
                    BsReturnItem::create(array_merge($bsItem, ['bs_return_id' => $bsReturn->id]));
                }
            }

            if ($depositUsed > 0) {
                $store->decrement('deposit_balance', $depositUsed);
                StoreDepositMutation::create([
                    'client_uuid' => (string) Str::uuid(),
                    'store_id' => $store->id,
                    'trip_id' => $trip->id,
                    'direction' => 'debit',
                    'amount' => $depositUsed,
                    'reference_type' => 'invoices',
                    'reference_id' => $invoice->id,
                    'created_at' => now(),
                ]);
            }

            if ($excessToDeposit > 0) {
                $store->increment('deposit_balance', $excessToDeposit);
                StoreDepositMutation::create([
                    'client_uuid' => (string) Str::uuid(),
                    'store_id' => $store->id,
                    'trip_id' => $trip->id,
                    'direction' => 'credit',
                    'amount' => $excessToDeposit,
                    'reference_type' => 'bs_returns',
                    'reference_id' => $invoice->id,
                    'created_at' => now(),
                ]);
            }

            if ($netPayable > 0 && $paymentMethod === 'cash' && $paidAmount > 0) {
                Payment::create([
                    'client_uuid' => $data['payment_client_uuid'] ?? (string) Str::uuid(),
                    'trip_id' => $trip->id,
                    'store_id' => $store->id,
                    'visit_id' => $visit->id,
                    'invoice_id' => $invoice->id,
                    'method' => 'cash',
                    'payment_scope' => 'new_invoice',
                    'amount' => $paidAmount,
                    'cash_received' => $cashReceived,
                    'change_amount' => $changeAmount,
                    'validation_status' => 'confirmed',
                    'created_by' => $actor->id,
                ]);
            } elseif ($netPayable > 0 && $paymentMethod === 'bank_transfer') {
                $transferAmount = isset($data['transfer_amount'])
                    ? min($netPayable, max(1, (int) $data['transfer_amount']))
                    : $netPayable;

                Payment::create([
                    'client_uuid' => $data['payment_client_uuid'] ?? (string) Str::uuid(),
                    'trip_id' => $trip->id,
                    'store_id' => $store->id,
                    'visit_id' => $visit->id,
                    'invoice_id' => $invoice->id,
                    'method' => 'bank_transfer',
                    'payment_scope' => 'new_invoice',
                    'amount' => $transferAmount,
                    'cash_received' => 0,
                    'change_amount' => 0,
                    'validation_status' => 'pending',
                    'created_by' => $actor->id,
                ]);
            }

            return $invoice->load('items.allocations', 'store', 'payments');
        });
    }

    public function submitStandaloneBsReturn(User $actor, array $data): BsReturn
    {
        return DB::transaction(function () use ($actor, $data): BsReturn {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = BsReturn::with('items')->where('client_uuid', $clientUuid)->first();
            if ($existing) {
                return $existing;
            }

            $trip = $this->resolver->resolveTrip(
                isset($data['trip_id']) ? (int) $data['trip_id'] : null,
                $data['trip_client_uuid'] ?? null,
                true
            );
            if ($trip->status !== 'active') {
                throw new DomainRuleException('Retur BS hanya bisa dicatat saat perjalanan Aktif.', 422, 'TRIP_NOT_ACTIVE');
            }

            $store = $this->resolver->resolveStore(
                isset($data['store_id']) ? (int) $data['store_id'] : null,
                $data['store_client_uuid'] ?? null,
                true
            );

            $visit = $this->resolver->resolveVisit(
                isset($data['visit_id']) ? (int) $data['visit_id'] : null,
                $data['visit_client_uuid'] ?? null
            );
            if (! $visit) {
                $visit = StoreVisit::create([
                    'client_uuid' => $data['visit_client_uuid'] ?? (string) Str::uuid(),
                    'trip_id' => $trip->id,
                    'store_id' => $store->id,
                    'visit_mode' => 'bs_return_only',
                    'entry_method' => ($data['entry_method'] ?? 'qr_scan') === 'manual_code' ? 'manual_code' : 'qr_scan',
                    'manual_code_reason' => $data['manual_code_reason'] ?? null,
                    'started_at' => $data['started_at'] ?? now(),
                    'ended_at' => now(),
                    'created_by' => $actor->id,
                ]);
            }

            $items = $data['items'] ?? [];
            if (count($items) === 0) {
                throw new DomainRuleException('Minimal 1 barang BS harus dimasukkan.', 422, 'EMPTY_BS_ITEMS');
            }

            $totalValue = 0;
            $prepared = [];
            foreach ($items as $bs) {
                $cat = $this->resolver->resolveBsCategory(
                    isset($bs['bs_category_id']) ? (int) $bs['bs_category_id'] : null,
                    $bs['bs_category_code'] ?? null
                );
                $qtyPak = (int) ($bs['qty_pak'] ?? 0);
                if ($qtyPak <= 0) {
                    throw new DomainRuleException('Jumlah barang BS harus lebih dari 0 Pak.', 422, 'INVALID_BS_QTY');
                }
                $unitVal = isset($bs['unit_value']) ? max(0, (int) $bs['unit_value']) : (int) $cat->deduction_value;
                $sub = $qtyPak * $unitVal;
                $totalValue += $sub;

                $prepared[] = [
                    'bs_category_id' => $cat->id,
                    'product_id' => isset($bs['product_id']) ? (int) $bs['product_id'] : null,
                    'warehouse_id' => isset($bs['warehouse_id']) ? (int) $bs['warehouse_id'] : $cat->default_warehouse_id,
                    'qty_pak' => $qtyPak,
                    'unit_value' => $unitVal,
                    'subtotal_value' => $sub,
                    'notes' => $bs['notes'] ?? null,
                ];
            }

            $bsReturn = BsReturn::create([
                'client_uuid' => $clientUuid,
                'trip_id' => $trip->id,
                'store_id' => $store->id,
                'visit_id' => $visit->id,
                'invoice_id' => null,
                'total_bs_value' => $totalValue,
                'deducted_to_invoice' => 0,
                'excess_to_deposit' => $totalValue,
                'created_by' => $actor->id,
                'created_at' => now(),
            ]);

            foreach ($prepared as $item) {
                BsReturnItem::create(array_merge($item, ['bs_return_id' => $bsReturn->id]));
            }

            $store->increment('deposit_balance', $totalValue);
            StoreDepositMutation::create([
                'client_uuid' => (string) Str::uuid(),
                'store_id' => $store->id,
                'trip_id' => $trip->id,
                'direction' => 'credit',
                'amount' => $totalValue,
                'reference_type' => 'bs_returns',
                'reference_id' => $bsReturn->id,
                'created_at' => now(),
            ]);

            return $bsReturn->load('items');
        });
    }

    public function payReceivable(User $actor, array $data, string $deviceId): Payment
    {
        return DB::transaction(function () use ($actor, $data): Payment {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = Payment::where('client_uuid', $clientUuid)->first();
            if ($existing) {
                return $existing;
            }

            $collectionTrip = $this->resolver->resolveTrip(
                isset($data['trip_id']) ? (int) $data['trip_id'] : null,
                $data['trip_client_uuid'] ?? null
            );
            $invoice = $this->resolver->resolveInvoice(
                isset($data['invoice_id']) ? (int) $data['invoice_id'] : null,
                $data['invoice_client_uuid'] ?? null,
                true
            );

            $confirmedPaid = (int) Payment::where('invoice_id', $invoice->id)
                ->where('validation_status', 'confirmed')
                ->sum('amount');

            $remaining = max(0, (int) $invoice->net_payable - $confirmedPaid);
            if ($remaining <= 0) {
                throw new DomainRuleException('Nota ini sudah lunas.', 422, 'INVOICE_ALREADY_PAID');
            }

            $method = ($data['method'] ?? 'cash') === 'bank_transfer' ? 'bank_transfer' : 'cash';
            $amount = (int) ($data['amount'] ?? 0);
            $cashReceived = max(0, (int) ($data['cash_received'] ?? $amount));
            if ($amount <= 0) {
                throw new DomainRuleException('Nominal pembayaran harus lebih dari Rp0.', 422, 'INVALID_PAYMENT_AMOUNT');
            }

            $applied = min($amount, $remaining);
            $change = $method === 'cash' ? max(0, $cashReceived - $applied) : 0;

            $payment = Payment::create([
                'client_uuid' => $clientUuid,
                'trip_id' => $collectionTrip->id,
                'store_id' => $invoice->store_id,
                'visit_id' => $data['visit_id'] ?? null,
                'invoice_id' => $invoice->id,
                'method' => $method,
                'payment_scope' => 'old_receivable',
                'amount' => $applied,
                'cash_received' => $method === 'cash' ? $cashReceived : 0,
                'change_amount' => $change,
                'validation_status' => $method === 'cash' ? 'confirmed' : 'pending',
                'created_by' => $actor->id,
            ]);

            if ($method === 'cash') {
                $newPaidTotal = $confirmedPaid + $applied;
                $invoice->update([
                    'paid_amount' => $newPaidTotal,
                    'payment_status' => $newPaidTotal >= (int) $invoice->net_payable ? 'paid' : 'partial',
                ]);
            }

            return $payment;
        });
    }

    public function reviseInvoice(User $actor, Invoice $invoice, array $data, string $deviceId): Invoice
    {
        return DB::transaction(function () use ($actor, $invoice, $data, $deviceId): Invoice {
            $lockedInvoice = Invoice::with('items.allocations', 'payments', 'trip', 'store')
                ->lockForUpdate()
                ->findOrFail($invoice->id);

            if ($lockedInvoice->trip->status !== 'active') {
                throw new DomainRuleException('Revisi nota hanya diizinkan selama perjalanan masih berstatus Aktif.', 422, 'TRIP_NOT_ACTIVE');
            }

            $reason = trim((string) ($data['reason'] ?? ''));
            if ($reason === '') {
                throw new DomainRuleException('Alasan revisi nota wajib diisi.', 422, 'REVISION_REASON_REQUIRED');
            }

            $newItemsInput = $data['items'] ?? [];
            if (count($newItemsInput) === 0) {
                throw new DomainRuleException('Daftar barang revisi tidak boleh kosong.', 422, 'EMPTY_REVISION_ITEMS');
            }

            $store = Store::lockForUpdate()->findOrFail($lockedInvoice->store_id);
            $beforeSnapshot = [
                'gross_total' => (int) $lockedInvoice->gross_total,
                'net_payable' => (int) $lockedInvoice->net_payable,
                'paid_amount' => (int) $lockedInvoice->paid_amount,
                'items' => $lockedInvoice->items->toArray(),
            ];

            // 1. Return old allocations back to their exact origin vehicles via revision_in with moving-average HPP recalculation
            foreach ($lockedInvoice->items as $oldItem) {
                foreach ($oldItem->allocations as $alloc) {
                    $curBal = $this->stockLedger->getVehicleStock(
                        $lockedInvoice->trip_id,
                        (int) $oldItem->product_id,
                        (int) $alloc->vehicle_id,
                        true
                    );
                    $curHpp = $this->hppService->getLatestUnitCostPak(
                        $lockedInvoice->trip_id,
                        (int) $oldItem->product_id,
                        (int) $alloc->vehicle_id
                    );
                    $returnedHpp = (int) ($alloc->unit_cost_pak ?? $curHpp);
                    $newHpp = $this->hppService->computeWeightedCost(
                        max(0, $curBal),
                        $curHpp,
                        (int) $alloc->qty_pak,
                        $returnedHpp
                    );

                    StockMutation::create([
                        'client_uuid' => (string) Str::uuid(),
                        'trip_id' => $lockedInvoice->trip_id,
                        'product_id' => $oldItem->product_id,
                        'vehicle_id' => $alloc->vehicle_id,
                        'direction' => 'in',
                        'type' => 'revision_in',
                        'qty_pak' => $alloc->qty_pak,
                        'unit_cost_pak' => $newHpp,
                        'reference_type' => 'invoices',
                        'reference_id' => $lockedInvoice->id,
                        'reason' => "Revisi nota {$lockedInvoice->invoice_no}: {$reason}",
                        'created_by' => $actor->id,
                        'created_at' => now(),
                    ]);
                }
            }

            InvoiceItem::where('invoice_id', $lockedInvoice->id)->delete();

            // 2. Re-allocate revised items across convoy vehicles
            $orderedVehicleIds = TripVehicle::where('trip_id', $lockedInvoice->trip_id)
                ->orderBy('deduction_priority')
                ->pluck('vehicle_id')
                ->map(fn ($v) => (int) $v)
                ->all();

            $newGrossTotal = 0;
            foreach ($newItemsInput as $line) {
                $product = $this->resolver->resolveProduct(
                    isset($line['product_id']) ? (int) $line['product_id'] : null,
                    $line['product_code'] ?? null
                );
                $qtyBal = (int) ($line['qty_bal'] ?? 0);
                $qtyPakRem = (int) ($line['qty_pak_remainder'] ?? 0);
                $qtyPakTotal = isset($line['qty_pak_total'])
                    ? (int) $line['qty_pak_total']
                    : (($qtyBal * (int) $product->pak_per_bal) + $qtyPakRem);
                if ($qtyPakTotal <= 0) {
                    throw new DomainRuleException("Kuantitas {$product->name} harus lebih dari 0 Pak.", 422, 'INVALID_QTY');
                }
                $sellPricePak = max(0, (int) ($line['sell_price_pak'] ?? $product->default_sell_price_pak));
                $subtotal = $qtyPakTotal * $sellPricePak;
                $newGrossTotal += $subtotal;

                $remaining = $qtyPakTotal;
                $allocs = [];
                $available = 0;
                foreach ($orderedVehicleIds as $vid) {
                    $bal = max(0, $this->stockLedger->getVehicleStock($lockedInvoice->trip_id, $product->id, $vid, true));
                    $available += $bal;
                    if ($remaining > 0 && $bal > 0) {
                        $take = min($bal, $remaining);
                        $hpp = $this->hppService->getLatestUnitCostPak($lockedInvoice->trip_id, $product->id, $vid);
                        $allocs[] = ['vehicle_id' => $vid, 'qty_pak' => $take, 'unit_cost_pak' => $hpp];
                        $remaining -= $take;
                    }
                }
                if ($remaining > 0) {
                    throw new DomainRuleException("Stok {$product->name} hanya tersedia {$available} Pak untuk revisi.", 422, 'INSUFFICIENT_FLEET_STOCK');
                }

                $invItem = InvoiceItem::create([
                    'invoice_id' => $lockedInvoice->id,
                    'product_id' => $product->id,
                    'qty_bal' => $qtyBal,
                    'qty_pak_remainder' => $qtyPakRem,
                    'qty_pak_total' => $qtyPakTotal,
                    'sell_price_pak' => $sellPricePak,
                    'subtotal' => $subtotal,
                ]);
                foreach ($allocs as $a) {
                    InvoiceItemAllocation::create([
                        'invoice_item_id' => $invItem->id,
                        'vehicle_id' => $a['vehicle_id'],
                        'qty_pak' => $a['qty_pak'],
                        'unit_cost_pak' => $a['unit_cost_pak'],
                    ]);
                    StockMutation::create([
                        'client_uuid' => (string) Str::uuid(),
                        'trip_id' => $lockedInvoice->trip_id,
                        'product_id' => $product->id,
                        'vehicle_id' => $a['vehicle_id'],
                        'direction' => 'out',
                        'type' => 'revision_out',
                        'qty_pak' => $a['qty_pak'],
                        'unit_cost_pak' => $a['unit_cost_pak'],
                        'reference_type' => 'invoices',
                        'reference_id' => $lockedInvoice->id,
                        'reason' => "Revisi keluar {$lockedInvoice->invoice_no}: {$reason}",
                        'created_by' => $actor->id,
                        'created_at' => now(),
                    ]);
                }
            }

            // Deposit protection check
            $bsDeduction = min((int) $lockedInvoice->bs_deduction_total, $newGrossTotal);
            $depositUsed = (int) $lockedInvoice->deposit_used;
            if ($depositUsed > max(0, $newGrossTotal - $bsDeduction)) {
                throw new DomainRuleException(
                    'Revisi ditolak karena total nota baru lebih kecil dari deposit toko yang sudah terpakai.',
                    422,
                    'DEPOSIT_ALREADY_CONSUMED'
                );
            }

            $newNetPayable = max(0, $newGrossTotal - $bsDeduction - $depositUsed);

            // Sync pending bank transfer amount with newNetPayable
            $pendingTransfer = Payment::where('invoice_id', $lockedInvoice->id)
                ->where('method', 'bank_transfer')
                ->where('validation_status', 'pending')
                ->first();
            if ($pendingTransfer) {
                if ($newNetPayable > 0) {
                    $pendingTransfer->update(['amount' => $newNetPayable]);
                } else {
                    $pendingTransfer->update(['validation_status' => 'rejected', 'amount' => 0]);
                }
            }

            $confirmedCashPaid = (int) Payment::where('invoice_id', $lockedInvoice->id)
                ->where('method', 'cash')
                ->where('validation_status', 'confirmed')
                ->sum('amount');
            $confirmedBankPaid = (int) Payment::where('invoice_id', $lockedInvoice->id)
                ->where('method', 'bank_transfer')
                ->where('validation_status', 'confirmed')
                ->sum('amount');
            $totalConfirmed = $confirmedCashPaid + $confirmedBankPaid;

            if ($totalConfirmed > $newNetPayable) {
                $excess = $totalConfirmed - $newNetPayable;
                $bankExcess = min($excess, $confirmedBankPaid);
                $cashExcess = $excess - $bankExcess;

                if ($bankExcess > 0) {
                    $store->increment('deposit_balance', $bankExcess);
                    StoreDepositMutation::create([
                        'client_uuid' => (string) Str::uuid(),
                        'store_id' => $store->id,
                        'trip_id' => $lockedInvoice->trip_id,
                        'direction' => 'credit',
                        'amount' => $bankExcess,
                        'reference_type' => 'invoice_revision_deposit',
                        'reference_id' => $lockedInvoice->id,
                        'created_at' => now(),
                    ]);
                }

                if ($cashExcess > 0) {
                    Payment::create([
                        'client_uuid' => (string) Str::uuid(),
                        'trip_id' => $lockedInvoice->trip_id,
                        'store_id' => $store->id,
                        'visit_id' => $lockedInvoice->visit_id,
                        'invoice_id' => $lockedInvoice->id,
                        'method' => 'cash',
                        'payment_scope' => 'old_receivable',
                        'amount' => -$cashExcess,
                        'cash_received' => 0,
                        'change_amount' => $cashExcess,
                        'validation_status' => 'confirmed',
                        'created_by' => $actor->id,
                    ]);
                }
            }

            $finalConfirmedPaid = min($newNetPayable, $totalConfirmed);
            $newStatus = $finalConfirmedPaid >= $newNetPayable
                ? 'paid'
                : ($finalConfirmedPaid > 0 ? 'partial' : 'unpaid');

            $lockedInvoice->update([
                'gross_total' => $newGrossTotal,
                'bs_deduction_total' => $bsDeduction,
                'net_payable' => $newNetPayable,
                'paid_amount' => $finalConfirmedPaid,
                'payment_status' => $newStatus,
                'is_revised' => true,
            ]);

            $lockedInvoice->refresh()->load('items.allocations', 'store', 'payments');

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'invoice_revision',
                'target_type' => 'invoices',
                'target_id' => $lockedInvoice->id,
                'reason' => $reason,
                'before_json' => $beforeSnapshot,
                'after_json' => [
                    'gross_total' => $newGrossTotal,
                    'net_payable' => $newNetPayable,
                    'paid_amount' => $finalConfirmedPaid,
                    'items' => $lockedInvoice->items->toArray(),
                ],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $lockedInvoice;
        });
    }
}
