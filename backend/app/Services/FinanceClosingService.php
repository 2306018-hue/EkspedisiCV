<?php

namespace App\Services;

use App\Exceptions\DomainRuleException;
use App\Models\AuditLog;
use App\Models\BsReturnItem;
use App\Models\Invoice;
use App\Models\Payment;
use App\Models\Product;
use App\Models\StockMutation;
use App\Models\Store;
use App\Models\StoreDepositMutation;
use App\Models\Trip;
use App\Models\TripClosing;
use App\Models\TripExpense;
use App\Models\User;
use App\Models\WarehousePurchase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class FinanceClosingService
{
    public function __construct(
        private readonly ClientUuidResolverService $resolver,
    ) {}

    public function recordExpense(User $actor, array $data): TripExpense
    {
        return DB::transaction(function () use ($actor, $data): TripExpense {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = TripExpense::where('client_uuid', $clientUuid)->first();
            if ($existing) {
                return $existing;
            }

            $trip = $this->resolver->resolveTrip(
                isset($data['trip_id']) ? (int) $data['trip_id'] : null,
                $data['trip_client_uuid'] ?? null,
                true
            );
            if ($trip->status !== 'active') {
                throw new DomainRuleException('Biaya operasional hanya dapat dicatat saat perjalanan Aktif.', 422, 'TRIP_NOT_ACTIVE');
            }

            $amount = (int) ($data['amount'] ?? 0);
            if ($amount <= 0) {
                throw new DomainRuleException('Nominal biaya harus lebih dari Rp0.', 422, 'INVALID_EXPENSE_AMOUNT');
            }

            return TripExpense::create([
                'client_uuid' => $clientUuid,
                'trip_id' => $trip->id,
                'category' => (string) ($data['category'] ?? 'Lainnya'),
                'description' => (string) ($data['description'] ?? ''),
                'amount' => $amount,
                'created_by' => $actor->id,
                'created_at' => $data['created_at'] ?? now(),
            ]);
        });
    }

    public function validateBankTransfer(User $actor, Payment $payment, array $data, string $deviceId): Payment
    {
        return DB::transaction(function () use ($actor, $payment, $data, $deviceId): Payment {
            $lockedPayment = Payment::lockForUpdate()->findOrFail($payment->id);
            if ($lockedPayment->method !== 'bank_transfer') {
                throw new DomainRuleException('Hanya pembayaran transfer bank yang memerlukan validasi Bos.', 422, 'NOT_BANK_TRANSFER');
            }

            $decision = ($data['decision'] ?? 'approve') === 'reject' ? 'rejected' : 'confirmed';
            if ($lockedPayment->validation_status === $decision) {
                return $lockedPayment;
            }
            if ($lockedPayment->validation_status !== 'pending') {
                throw new DomainRuleException('Status transfer ini sudah divalidasi sebelumnya.', 422, 'ALREADY_VALIDATED');
            }

            $reason = trim((string) ($data['reason'] ?? ''));

            if ($decision === 'rejected') {
                if ($reason === '') {
                    throw new DomainRuleException('Alasan penolakan transfer wajib diisi.', 422, 'REJECTION_REASON_REQUIRED');
                }
                $lockedPayment->update(['validation_status' => 'rejected']);
                AuditLog::create([
                    'actor_id' => $actor->id,
                    'action' => 'bank_transfer_rejected',
                    'target_type' => 'payments',
                    'target_id' => $lockedPayment->id,
                    'reason' => $reason,
                    'device_id' => $deviceId,
                    'created_at' => now(),
                ]);

                return $lockedPayment;
            }

            // Approve transfer
            if ($lockedPayment->invoice_id !== null) {
                $invoice = Invoice::lockForUpdate()->findOrFail($lockedPayment->invoice_id);
                $confirmedBefore = (int) Payment::where('invoice_id', $invoice->id)
                    ->where('validation_status', 'confirmed')
                    ->sum('amount');

                $newConfirmedTotal = $confirmedBefore + (int) $lockedPayment->amount;
                $excess = max(0, $newConfirmedTotal - (int) $invoice->net_payable);

                if ($excess > 0) {
                    $resolution = $data['collision_resolution'] ?? null; // deposit | refund
                    if (! in_array($resolution, ['deposit', 'refund'], true)) {
                        throw new DomainRuleException(
                            "Bentrok pembayaran terdeteksi! Nota {$invoice->invoice_no} mengalami kelebihan bayar Rp".number_format($excess, 0, ',', '.').'. Pilih penyelesaian menjadi Deposit Toko atau Pengembalian Tunai.',
                            422,
                            'PAYMENT_COLLISION_DETECTED',
                            ['excess_amount' => [(string) $excess]]
                        );
                    }
                    if ($reason === '') {
                        throw new DomainRuleException('Alasan penyelesaian bentrok pembayaran wajib diisi.', 422, 'COLLISION_REASON_REQUIRED');
                    }

                    if ($resolution === 'deposit') {
                        $store = Store::lockForUpdate()->findOrFail($invoice->store_id);
                        $store->increment('deposit_balance', $excess);
                        StoreDepositMutation::create([
                            'client_uuid' => (string) Str::uuid(),
                            'store_id' => $store->id,
                            'trip_id' => $lockedPayment->trip_id,
                            'direction' => 'credit',
                            'amount' => $excess,
                            'reference_type' => 'payment_collision_deposit',
                            'reference_id' => $lockedPayment->id,
                            'created_at' => now(),
                        ]);
                    } else {
                        $activeTrip = Trip::where('status', 'active')->latest('id')->first();
                        $refundTripId = $activeTrip ? $activeTrip->id : $lockedPayment->trip_id;
                        Payment::create([
                            'client_uuid' => (string) Str::uuid(),
                            'trip_id' => $refundTripId,
                            'store_id' => $invoice->store_id,
                            'visit_id' => $lockedPayment->visit_id,
                            'invoice_id' => $invoice->id,
                            'method' => 'cash',
                            'payment_scope' => 'old_receivable',
                            'amount' => -$excess,
                            'cash_received' => 0,
                            'change_amount' => $excess,
                            'validation_status' => 'confirmed',
                            'created_by' => $actor->id,
                        ]);
                    }

                    AuditLog::create([
                        'actor_id' => $actor->id,
                        'action' => 'payment_collision_'.$resolution,
                        'target_type' => 'payments',
                        'target_id' => $lockedPayment->id,
                        'reason' => $reason,
                        'after_json' => ['excess_amount' => $excess, 'invoice_id' => $invoice->id],
                        'device_id' => $deviceId,
                        'created_at' => now(),
                    ]);
                }

                $lockedPayment->update(['validation_status' => 'confirmed']);

                $cappedPaid = min((int) $invoice->net_payable, $newConfirmedTotal);
                $invoice->update([
                    'paid_amount' => $cappedPaid,
                    'payment_status' => $cappedPaid >= (int) $invoice->net_payable ? 'paid' : ($cappedPaid > 0 ? 'partial' : 'unpaid'),
                ]);
            } else {
                $lockedPayment->update(['validation_status' => 'confirmed']);
            }

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'bank_transfer_approved',
                'target_type' => 'payments',
                'target_id' => $lockedPayment->id,
                'reason' => $reason !== '' ? $reason : 'Validasi transfer bank disetujui Bos',
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $lockedPayment;
        });
    }

    /**
     * @return array<string, mixed>
     */
    public function computeTripSummary(Trip $trip, bool $includeFinancials = true): array
    {
        if ($trip->status === 'closed' && $trip->closing) {
            $closing = $trip->closing;
            $base = [
                'trip_id' => $trip->id,
                'trip_code' => $trip->trip_code,
                'status' => $trip->status,
                'opening_cash' => (int) $closing->opening_cash,
                'cash_new_invoices' => (int) $closing->cash_new_invoices,
                'cash_old_receivables' => (int) $closing->cash_old_receivables,
                'total_expenses' => (int) $closing->total_expenses,
                'kas_wajib_setor' => (int) $closing->kas_wajib_setor,
                'stores_served' => (int) Invoice::where('trip_id', $trip->id)->distinct('store_id')->count('store_id'),
                'pending_transfers_count' => (int) Payment::where('trip_id', $trip->id)
                    ->where('method', 'bank_transfer')
                    ->where('validation_status', 'pending')
                    ->count(),
            ];
            if ($includeFinancials) {
                $base['gross_revenue'] = (int) $closing->gross_revenue;
                $base['total_hpp'] = (int) $closing->total_hpp;
                $base['gross_profit'] = (int) $closing->gross_profit;
                $base['bs_variance_total'] = (int) $closing->bs_variance_total;
                $base['crew_commission'] = (int) $closing->crew_commission;
                $base['net_profit'] = (int) $closing->net_profit;
                $base['bs_recap'] = $closing->bs_recap_json;
                $base['reconciliation_note'] = $closing->reconciliation_note;

                $extra = $this->buildDetailedClosingMetrics($trip, $this->loadClosedStoreDebts($trip->id));
                $base = array_merge($base, $extra);
            }

            return $base;
        }

        $cashNew = (int) Payment::where('trip_id', $trip->id)
            ->where('method', 'cash')
            ->where('payment_scope', 'new_invoice')
            ->where('validation_status', 'confirmed')
            ->sum('amount');

        $cashOld = (int) Payment::where('trip_id', $trip->id)
            ->where('method', 'cash')
            ->where('payment_scope', 'old_receivable')
            ->where('validation_status', 'confirmed')
            ->sum('amount');

        $expenses = (int) TripExpense::where('trip_id', $trip->id)->sum('amount');
        $kasWajibSetor = (int) $trip->opening_cash + $cashNew + $cashOld - $expenses;

        $pendingTransfers = (int) Payment::where('trip_id', $trip->id)
            ->where('method', 'bank_transfer')
            ->where('validation_status', 'pending')
            ->count();

        $summary = [
            'trip_id' => $trip->id,
            'trip_code' => $trip->trip_code,
            'status' => $trip->status,
            'opening_cash' => (int) $trip->opening_cash,
            'cash_new_invoices' => $cashNew,
            'cash_old_receivables' => $cashOld,
            'total_expenses' => $expenses,
            'kas_wajib_setor' => $kasWajibSetor,
            'stores_served' => (int) Invoice::where('trip_id', $trip->id)->distinct('store_id')->count('store_id'),
            'pending_transfers_count' => $pendingTransfers,
        ];

        if ($includeFinancials) {
            $grossRevenue = (int) Invoice::where('trip_id', $trip->id)->sum('gross_total');

            $allocRows = DB::table('invoice_item_allocations as a')
                ->join('invoice_items as ii', 'ii.id', '=', 'a.invoice_item_id')
                ->join('invoices as inv', 'inv.id', '=', 'ii.invoice_id')
                ->where('inv.trip_id', $trip->id)
                ->select('ii.product_id', 'a.qty_pak', 'a.unit_cost_pak')
                ->get();

            $totalHpp = 0;
            foreach ($allocRows as $ar) {
                $unitCost = $ar->unit_cost_pak !== null
                    ? (int) $ar->unit_cost_pak
                    : (int) (Product::where('id', $ar->product_id)->value('default_modal_pak') ?? 0);
                $totalHpp += ((int) $ar->qty_pak * $unitCost);
            }

            $bsVariance = (int) WarehousePurchase::where('trip_id', $trip->id)->sum('bs_variance');
            $grossProfit = $grossRevenue - $totalHpp;

            $bsItems = BsReturnItem::query()
                ->join('bs_returns as br', 'br.id', '=', 'bs_return_items.bs_return_id')
                ->leftJoin('warehouses as w', 'w.id', '=', 'bs_return_items.warehouse_id')
                ->leftJoin('bs_categories as c', 'c.id', '=', 'bs_return_items.bs_category_id')
                ->where('br.trip_id', $trip->id)
                ->select(
                    'bs_return_items.warehouse_id',
                    DB::raw("COALESCE(w.name, 'Tanpa Gudang') as warehouse_name"),
                    'c.name as category_name',
                    DB::raw('SUM(bs_return_items.qty_pak) as total_qty_pak'),
                    DB::raw('SUM(bs_return_items.subtotal_value) as total_value')
                )
                ->groupBy('bs_return_items.warehouse_id', 'w.name', 'c.name')
                ->get()
                ->toArray();

            $summary['gross_revenue'] = $grossRevenue;
            $summary['total_hpp'] = $totalHpp;
            $summary['gross_profit'] = $grossProfit;
            $summary['bs_variance_total'] = $bsVariance;
            $summary['crew_commission'] = 0;
            $summary['net_profit'] = $grossProfit - $expenses + $bsVariance;
            $summary['bs_recap'] = $bsItems;
            $summary = array_merge($summary, $this->buildDetailedClosingMetrics($trip));
        }

        return $summary;
    }

    public function closeTrip(User $actor, Trip $trip, array $data, string $deviceId): TripClosing
    {
        return DB::transaction(function () use ($actor, $trip, $data, $deviceId): TripClosing {
            $lockedTrip = Trip::lockForUpdate()->findOrFail($trip->id);
            if ($lockedTrip->status === 'closed' && $lockedTrip->closing) {
                return $lockedTrip->closing;
            }
            if ($lockedTrip->status === 'prep') {
                throw new DomainRuleException('Perjalanan fase Persiapan belum dimulai. Mulai perjalanan sebelum menutupnya.', 422, 'TRIP_NOT_STARTED');
            }

            $summary = $this->computeTripSummary($lockedTrip, true);
            $commission = max(0, (int) ($data['crew_commission'] ?? 0));
            $netProfit = (int) $summary['gross_profit'] - (int) $summary['total_expenses'] + (int) $summary['bs_variance_total'] - $commission;
            $note = isset($data['reconciliation_note']) ? trim((string) $data['reconciliation_note']) : null;

            $closing = TripClosing::create([
                'client_uuid' => $data['client_uuid'] ?? (string) Str::uuid(),
                'trip_id' => $lockedTrip->id,
                'opening_cash' => $summary['opening_cash'],
                'cash_new_invoices' => $summary['cash_new_invoices'],
                'cash_old_receivables' => $summary['cash_old_receivables'],
                'total_expenses' => $summary['total_expenses'],
                'kas_wajib_setor' => $summary['kas_wajib_setor'],
                'gross_revenue' => $summary['gross_revenue'],
                'total_hpp' => $summary['total_hpp'],
                'gross_profit' => $summary['gross_profit'],
                'bs_variance_total' => $summary['bs_variance_total'],
                'crew_commission' => $commission,
                'net_profit' => $netProfit,
                'reconciliation_note' => $note,
                'bs_recap_json' => $summary['bs_recap'],
                'closed_by' => $actor->id,
                'closed_at' => now(),
            ]);

            $lockedTrip->update([
                'status' => 'closed',
                'closed_at' => now(),
            ]);

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'trip_closed',
                'target_type' => 'trips',
                'target_id' => $lockedTrip->id,
                'reason' => $note ?: 'Penutupan & penguncian perjalanan oleh Bos',
                'after_json' => [
                    'kas_wajib_setor' => $closing->kas_wajib_setor,
                    'crew_commission' => $commission,
                    'net_profit' => $netProfit,
                    'total_bs_qty_pak' => $summary['total_bs_qty_pak'] ?? 0,
                    'total_store_debt_outstanding' => $summary['total_store_debt_outstanding'] ?? 0,
                    'total_remaining_pak' => $summary['total_remaining_pak'] ?? 0,
                    'total_remaining_hpp_value' => $summary['total_remaining_hpp_value'] ?? 0,
                    'store_debts' => $summary['store_debts'] ?? [],
                ],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $closing;
        });
    }

    /**
     * @return list<array<string, mixed>>|null
     */
    private function loadClosedStoreDebts(int $tripId): ?array
    {
        $audit = AuditLog::where('action', 'trip_closed')
            ->where('target_type', 'trips')
            ->where('target_id', $tripId)
            ->orderByDesc('id')
            ->first();

        if (! $audit || ! is_array($audit->after_json)) {
            return null;
        }

        $debts = $audit->after_json['store_debts'] ?? null;

        return is_array($debts) ? array_values($debts) : null;
    }

    /**
     * @param list<array<string, mixed>>|null $snapshotStoreDebts
     * @return array<string, mixed>
     */
    private function buildDetailedClosingMetrics(Trip $trip, ?array $snapshotStoreDebts = null): array
    {
        $pendingTransferTotal = (int) Payment::where('trip_id', $trip->id)
            ->where('method', 'bank_transfer')
            ->where('validation_status', 'pending')
            ->sum('amount');

        $confirmedTransferTotal = (int) Payment::where('trip_id', $trip->id)
            ->where('method', 'bank_transfer')
            ->where('validation_status', 'confirmed')
            ->sum('amount');

        $bsRows = BsReturnItem::query()
            ->join('bs_returns as br', 'br.id', '=', 'bs_return_items.bs_return_id')
            ->leftJoin('products as p', 'p.id', '=', 'bs_return_items.product_id')
            ->leftJoin('bs_categories as c', 'c.id', '=', 'bs_return_items.bs_category_id')
            ->leftJoin('warehouses as w', 'w.id', '=', 'bs_return_items.warehouse_id')
            ->leftJoin('stores as s', 's.id', '=', 'br.store_id')
            ->where('br.trip_id', $trip->id)
            ->orderByRaw('CASE WHEN p.pak_per_bal IS NULL THEN 1 ELSE 0 END, p.pak_per_bal ASC, p.name ASC')
            ->select(
                'p.id as product_id',
                'p.name as product_name',
                'p.pak_per_bal',
                'c.name as category_name',
                DB::raw("COALESCE(w.name, 'Tanpa Gudang') as warehouse_name"),
                DB::raw("COALESCE(s.name, 'Toko') as store_name"),
                'bs_return_items.qty_pak',
                'bs_return_items.subtotal_value'
            )
            ->get();

        $bsDetailedItems = [];
        $totalBsQtyPak = 0;
        foreach ($bsRows as $row) {
            $qtyPak = (int) $row->qty_pak;
            $totalBsQtyPak += $qtyPak;
            $pakPerBal = $row->pak_per_bal !== null ? (int) $row->pak_per_bal : null;
            $bsDetailedItems[] = [
                'product_id' => $row->product_id !== null ? (int) $row->product_id : null,
                'product_name' => $row->product_name,
                'pak_per_bal' => $pakPerBal,
                'pack_size_label' => ($pakPerBal !== null && $pakPerBal > 0)
                    ? "Isi {$pakPerBal}/Bal"
                    : 'Campur / Umum',
                'category_name' => (string) ($row->category_name ?? 'BS'),
                'warehouse_name' => (string) $row->warehouse_name,
                'store_name' => (string) $row->store_name,
                'qty_pak' => $qtyPak,
                'subtotal_value' => (int) $row->subtotal_value,
            ];
        }

        if ($snapshotStoreDebts !== null) {
            $storeDebts = $snapshotStoreDebts;
        } else {
            $unpaidRows = Invoice::query()
                ->join('stores as s', 's.id', '=', 'invoices.store_id')
                ->whereIn('invoices.payment_status', ['unpaid', 'partial'])
                ->select(
                    'invoices.store_id',
                    's.code as store_code',
                    's.name as store_name',
                    's.owner_name',
                    'invoices.trip_id',
                    'invoices.net_payable',
                    'invoices.paid_amount',
                    'invoices.due_date'
                )
                ->get();

            $byStore = [];
            $today = now()->toDateString();
            foreach ($unpaidRows as $inv) {
                $remaining = max(0, (int) $inv->net_payable - (int) $inv->paid_amount);
                if ($remaining <= 0) {
                    continue;
                }
                $sid = (int) $inv->store_id;
                if (! isset($byStore[$sid])) {
                    $byStore[$sid] = [
                        'store_id' => $sid,
                        'store_code' => (string) $inv->store_code,
                        'store_name' => (string) $inv->store_name,
                        'owner_name' => $inv->owner_name,
                        'unpaid_invoice_count' => 0,
                        'trip_new_debt' => 0,
                        'total_outstanding_debt' => 0,
                        'nearest_due_date' => null,
                        'has_overdue' => false,
                    ];
                }
                $byStore[$sid]['unpaid_invoice_count']++;
                $byStore[$sid]['total_outstanding_debt'] += $remaining;
                if ((int) $inv->trip_id === $trip->id) {
                    $byStore[$sid]['trip_new_debt'] += $remaining;
                }
                $dueDate = $inv->due_date !== null ? substr((string) $inv->due_date, 0, 10) : null;
                if ($dueDate !== null && $dueDate !== '') {
                    if ($byStore[$sid]['nearest_due_date'] === null || $dueDate < $byStore[$sid]['nearest_due_date']) {
                        $byStore[$sid]['nearest_due_date'] = $dueDate;
                    }
                    if ($dueDate <= $today) {
                        $byStore[$sid]['has_overdue'] = true;
                    }
                }
            }
            $storeDebts = array_values($byStore);
            usort($storeDebts, fn (array $a, array $b) => $b['total_outstanding_debt'] <=> $a['total_outstanding_debt']);
        }

        $totalStoreDebtOutstanding = array_sum(array_map(fn (array $d) => (int) ($d['total_outstanding_debt'] ?? 0), $storeDebts));
        $totalTripNewDebt = array_sum(array_map(fn (array $d) => (int) ($d['trip_new_debt'] ?? 0), $storeDebts));

        $stockRows = StockMutation::query()
            ->join('products as p', 'p.id', '=', 'stock_mutations.product_id')
            ->join('vehicles as v', 'v.id', '=', 'stock_mutations.vehicle_id')
            ->where('stock_mutations.trip_id', $trip->id)
            ->selectRaw(
                'stock_mutations.product_id, p.code as product_code, p.name as product_name, p.pak_per_bal, p.default_modal_pak, ' .
                'stock_mutations.vehicle_id, v.name as vehicle_name, ' .
                "SUM(CASE WHEN stock_mutations.direction = 'in' THEN stock_mutations.qty_pak ELSE -stock_mutations.qty_pak END) as qty_pak, " .
                "SUM(CASE WHEN stock_mutations.direction = 'in' THEN stock_mutations.qty_pak * COALESCE(stock_mutations.unit_cost_pak, p.default_modal_pak) " .
                'ELSE -(stock_mutations.qty_pak * COALESCE(stock_mutations.unit_cost_pak, p.default_modal_pak)) END) as hpp_value'
            )
            ->groupBy('stock_mutations.product_id', 'p.code', 'p.name', 'p.pak_per_bal', 'p.default_modal_pak', 'stock_mutations.vehicle_id', 'v.name')
            ->havingRaw("SUM(CASE WHEN stock_mutations.direction = 'in' THEN stock_mutations.qty_pak ELSE -stock_mutations.qty_pak END) > 0")
            ->orderByRaw('p.pak_per_bal ASC, p.name ASC, v.name ASC')
            ->get();

        $byProduct = [];
        $totalRemainingPak = 0;
        $totalRemainingHppValue = 0;
        foreach ($stockRows as $sr) {
            $pid = (int) $sr->product_id;
            $qtyPak = (int) $sr->qty_pak;
            $hppVal = max(0, (int) $sr->hpp_value);
            if ($hppVal === 0 && $qtyPak > 0) {
                $hppVal = $qtyPak * (int) $sr->default_modal_pak;
            }
            if (! isset($byProduct[$pid])) {
                $byProduct[$pid] = [
                    'product_id' => $pid,
                    'product_code' => (string) $sr->product_code,
                    'product_name' => (string) $sr->product_name,
                    'pak_per_bal' => (int) $sr->pak_per_bal,
                    'total_pak' => 0,
                    'total_hpp_value' => 0,
                    'vehicles' => [],
                ];
            }
            $byProduct[$pid]['total_pak'] += $qtyPak;
            $byProduct[$pid]['total_hpp_value'] += $hppVal;
            $byProduct[$pid]['vehicles'][] = [
                'vehicle_id' => (int) $sr->vehicle_id,
                'vehicle_name' => (string) $sr->vehicle_name,
                'qty_pak' => $qtyPak,
            ];
            $totalRemainingPak += $qtyPak;
            $totalRemainingHppValue += $hppVal;
        }

        return [
            'total_bs_qty_pak' => $totalBsQtyPak,
            'pending_transfer_total' => $pendingTransferTotal,
            'confirmed_transfer_total' => $confirmedTransferTotal,
            'bs_detailed_items' => $bsDetailedItems,
            'store_debts' => $storeDebts,
            'total_store_debt_outstanding' => $totalStoreDebtOutstanding,
            'total_trip_new_debt' => $totalTripNewDebt,
            'remaining_stocks' => array_values($byProduct),
            'total_remaining_pak' => $totalRemainingPak,
            'total_remaining_hpp_value' => $totalRemainingHppValue,
        ];
    }

    public function handoverPrimaryDevice(User $actor, Trip $trip, array $data, string $deviceId): Trip
    {
        return DB::transaction(function () use ($actor, $trip, $data, $deviceId): Trip {
            $lockedTrip = Trip::lockForUpdate()->findOrFail($trip->id);
            $newDeviceId = trim((string) ($data['new_primary_device_id'] ?? $deviceId));
            $reason = trim((string) ($data['reason'] ?? 'Serah terima HP Utama pencatat transaksi'));

            if ($newDeviceId === '') {
                throw new DomainRuleException('ID perangkat HP Utama baru wajib diisi.', 422, 'DEVICE_ID_REQUIRED');
            }

            $oldDeviceId = $lockedTrip->primary_device_id;
            $lockedTrip->update(['primary_device_id' => $newDeviceId]);

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'primary_device_handover',
                'target_type' => 'trips',
                'target_id' => $lockedTrip->id,
                'reason' => $reason,
                'before_json' => ['primary_device_id' => $oldDeviceId],
                'after_json' => ['primary_device_id' => $newDeviceId],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $lockedTrip;
        });
    }
}
