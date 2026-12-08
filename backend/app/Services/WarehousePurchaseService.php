<?php

namespace App\Services;

use App\Exceptions\DomainRuleException;
use App\Models\AuditLog;
use App\Models\OcrDraft;
use App\Models\ProductAlias;
use App\Models\StockMutation;
use App\Models\User;
use App\Models\WarehousePurchase;
use App\Models\WarehousePurchaseItem;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class WarehousePurchaseService
{
    public function __construct(
        private readonly ClientUuidResolverService $resolver,
        private readonly StockLedgerService $stockLedger,
        private readonly MovingAverageCostService $hppService,
    ) {}

    /**
     * @return array<string, mixed>
     */
    public function checkObligations(int $warehouseId): array
    {
        $warehouse = $this->resolver->resolveWarehouse($warehouseId);
        $unpaidPurchases = WarehousePurchase::where('warehouse_id', $warehouse->id)
            ->whereIn('payment_status', ['unpaid', 'partial'])
            ->orderBy('purchased_at')
            ->get(['id', 'invoice_no', 'total_cost', 'paid_amount', 'payment_status', 'purchased_at']);

        $unpaidSum = 0;
        foreach ($unpaidPurchases as $p) {
            $unpaidSum += max(0, (int) $p->total_cost - (int) $p->paid_amount);
        }

        $totalObligation = max((int) $warehouse->payable_balance, $unpaidSum);

        return [
            'warehouse_id' => $warehouse->id,
            'warehouse_name' => $warehouse->name,
            'payable_balance' => (int) $warehouse->payable_balance,
            'unpaid_invoice_total' => $unpaidSum,
            'total_obligation' => $totalObligation,
            'has_obligation' => $totalObligation > 0,
            'unpaid_purchases' => $unpaidPurchases,
        ];
    }

    public function recordPurchase(User $actor, array $data, string $deviceId): WarehousePurchase
    {
        return DB::transaction(function () use ($actor, $data, $deviceId): WarehousePurchase {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = WarehousePurchase::with('items')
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
            if ($trip->status === 'closed') {
                throw new DomainRuleException(
                    'Perjalanan sudah ditutup dan terkunci permanen.',
                    422,
                    'TRIP_CLOSED'
                );
            }

            $warehouse = $this->resolver->resolveWarehouse(
                isset($data['warehouse_id']) ? (int) $data['warehouse_id'] : null,
                $data['warehouse_code'] ?? null
            );

            $obligations = $this->checkObligations($warehouse->id);
            $overrideReason = trim((string) ($data['obligation_override_reason'] ?? ''));
            if ($obligations['has_obligation'] && $overrideReason === '') {
                throw new DomainRuleException(
                    'Gudang ini masih memiliki kewajiban/tunggakan sebesar Rp'.number_format((int) $obligations['total_obligation'], 0, ',', '.').'. Masukkan alasan izin lanjut atau selesaikan dahulu.',
                    422,
                    'WAREHOUSE_OBLIGATION_EXISTS',
                    ['obligation' => ['Gudang memiliki tunggakan belum lunas.']]
                );
            }

            if ($obligations['has_obligation'] && $overrideReason !== '') {
                AuditLog::create([
                    'actor_id' => $actor->id,
                    'action' => 'warehouse_obligation_override',
                    'target_type' => 'warehouses',
                    'target_id' => $warehouse->id,
                    'reason' => $overrideReason,
                    'after_json' => ['total_obligation' => $obligations['total_obligation']],
                    'device_id' => $deviceId,
                    'created_at' => now(),
                ]);
            }

            $items = $data['items'] ?? [];
            if (count($items) === 0) {
                throw new DomainRuleException('Minimal 1 barang pembelian harus diisi.', 422, 'EMPTY_PURCHASE_ITEMS');
            }

            $bsOriginTotal = max(0, (int) ($data['bs_origin_total'] ?? 0));
            $bsCreditActual = max(0, (int) ($data['bs_credit_actual'] ?? 0));
            $bsVariance = $bsCreditActual - $bsOriginTotal;

            $sourceType = ($data['source_type'] ?? 'manual') === 'ocr' ? 'ocr' : 'manual';
            $photoPath = $data['photo_path'] ?? null;

            $purchase = WarehousePurchase::create([
                'client_uuid' => $clientUuid,
                'trip_id' => $trip->id,
                'warehouse_id' => $warehouse->id,
                'invoice_no' => $data['invoice_no'] ?? ('BELI-'.now()->format('Ymd-His')),
                'source_type' => $sourceType,
                'photo_path' => $photoPath,
                'total_cost' => 0,
                'paid_amount' => 0,
                'payment_status' => 'paid',
                'bs_origin_total' => $bsOriginTotal,
                'bs_credit_actual' => $bsCreditActual,
                'bs_variance' => $bsVariance,
                'purchased_at' => $data['purchased_at'] ?? now(),
                'created_by' => $actor->id,
            ]);

            $totalCost = 0;
            foreach ($items as $item) {
                $product = $this->resolver->resolveProduct(
                    isset($item['product_id']) ? (int) $item['product_id'] : null,
                    $item['product_code'] ?? null
                );
                $vehicle = $this->resolver->resolveVehicle(
                    isset($item['vehicle_id']) ? (int) $item['vehicle_id'] : null,
                    $item['vehicle_code'] ?? null
                );

                $qtyBal = (int) ($item['qty_bal'] ?? 0);
                $qtyPakRemainder = (int) ($item['qty_pak_remainder'] ?? 0);
                if ($qtyBal < 0 || $qtyPakRemainder < 0) {
                    throw new DomainRuleException('Jumlah Bal/Pak tidak boleh bernilai negatif.', 422, 'NEGATIVE_QTY');
                }

                $qtyPakTotal = isset($item['qty_pak_total'])
                    ? (int) $item['qty_pak_total']
                    : (($qtyBal * (int) $product->pak_per_bal) + $qtyPakRemainder);

                if ($qtyPakTotal <= 0) {
                    throw new DomainRuleException("Jumlah barang untuk {$product->name} harus lebih dari 0 Pak.", 422, 'INVALID_QTY');
                }

                $unitCostPak = (int) ($item['unit_cost_pak'] ?? 0);
                if ($unitCostPak < 0) {
                    throw new DomainRuleException('Harga beli per Pak tidak boleh negatif.', 422, 'NEGATIVE_COST');
                }

                $subtotal = $qtyPakTotal * $unitCostPak;
                $totalCost += $subtotal;

                WarehousePurchaseItem::create([
                    'purchase_id' => $purchase->id,
                    'product_id' => $product->id,
                    'vehicle_id' => $vehicle->id,
                    'qty_bal' => $qtyBal,
                    'qty_pak_remainder' => $qtyPakRemainder,
                    'qty_pak_total' => $qtyPakTotal,
                    'unit_cost_pak' => $unitCostPak,
                    'subtotal_cost' => $subtotal,
                ]);

                $currentBalance = $this->stockLedger->getVehicleStock($trip->id, $product->id, $vehicle->id, true);
                $currentHpp = $this->hppService->getLatestUnitCostPak($trip->id, $product->id, $vehicle->id);
                $newHpp = $this->hppService->computeWeightedCost($currentBalance, $currentHpp, $qtyPakTotal, $unitCostPak);

                StockMutation::create([
                    'client_uuid' => (string) Str::uuid(),
                    'trip_id' => $trip->id,
                    'product_id' => $product->id,
                    'vehicle_id' => $vehicle->id,
                    'direction' => 'in',
                    'type' => 'purchase_in',
                    'qty_pak' => $qtyPakTotal,
                    'unit_cost_pak' => $newHpp,
                    'reference_type' => 'warehouse_purchases',
                    'reference_id' => $purchase->id,
                    'reason' => "Beli dari {$warehouse->name} ({$purchase->invoice_no})",
                    'created_by' => $actor->id,
                    'created_at' => now(),
                ]);
            }

            $paidAmount = isset($data['paid_amount']) ? max(0, (int) $data['paid_amount']) : $totalCost;
            $paymentStatus = $paidAmount >= $totalCost ? 'paid' : ($paidAmount > 0 ? 'partial' : 'unpaid');

            $purchase->update([
                'total_cost' => $totalCost,
                'paid_amount' => $paidAmount,
                'payment_status' => $paymentStatus,
            ]);

            $unpaidDelta = max(0, $totalCost - $paidAmount);
            if ($unpaidDelta > 0) {
                $warehouse->increment('payable_balance', $unpaidDelta);
            }

            return $purchase->load('items.product', 'items.vehicle', 'warehouse');
        });
    }

    /**
     * @return array<string, string>
     */
    public function uploadOcrPhoto(UploadedFile $photo): array
    {
        $ext = strtolower($photo->guessExtension() ?: $photo->extension() ?: 'jpg');
        if (! in_array($ext, ['jpg', 'jpeg', 'png', 'webp'], true)) {
            $ext = 'jpg';
        }
        $safeName = Str::random(40).'.'.$ext;
        $dir = 'ocr_receipts/'.now()->format('Y/m');
        $path = $photo->storeAs($dir, $safeName, 'public');

        return [
            'photo_path' => (string) $path,
            'photo_url' => asset('storage/'.$path),
        ];
    }

    public function saveOcrDraft(User $actor, array $data): OcrDraft
    {
        $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
        $trip = $this->resolver->resolveTrip(
            isset($data['trip_id']) ? (int) $data['trip_id'] : null,
            $data['trip_client_uuid'] ?? null
        );
        $warehouse = $this->resolver->resolveWarehouse(
            isset($data['warehouse_id']) ? (int) $data['warehouse_id'] : null,
            $data['warehouse_code'] ?? null
        );

        return OcrDraft::updateOrCreate(
            ['client_uuid' => $clientUuid],
            [
                'trip_id' => $trip->id,
                'warehouse_id' => $warehouse->id,
                'invoice_no' => $data['invoice_no'] ?? null,
                'photo_path' => $data['photo_path'] ?? null,
                'raw_ocr_text' => (string) ($data['raw_ocr_text'] ?? ''),
                'items_json' => $data['items_json'] ?? [],
                'status' => ($data['status'] ?? 'draft') === 'finalized' ? 'finalized' : 'draft',
                'created_by' => $actor->id,
            ]
        );
    }

    public function finalizeOcrPurchase(User $actor, array $data, string $deviceId): WarehousePurchase
    {
        $photoPath = trim((string) ($data['photo_path'] ?? ''));
        if ($photoPath === '') {
            throw new DomainRuleException(
                'Finalisasi nota OCR wajib melampirkan arsip foto nota yang sudah diunggah ke server. Simpan sebagai Draf Luring atau beralih ke Input Manual jika belum ada foto.',
                422,
                'OCR_PHOTO_REQUIRED',
                ['photo_path' => ['Foto arsip nota OCR wajib diunggah terlebih dahulu.']]
            );
        }

        return DB::transaction(function () use ($actor, $data, $deviceId): WarehousePurchase {
            $data['source_type'] = 'ocr';
            $purchase = $this->recordPurchase($actor, $data, $deviceId);

            $warehouseId = $purchase->warehouse_id;
            $verificationLines = $data['verification_lines'] ?? [];
            $auditLines = [];

            foreach ($verificationLines as $line) {
                $rawText = trim((string) ($line['raw_text'] ?? ''));
                $normalized = mb_strtolower(
                    trim((string) preg_replace('/\s+/u', ' ', $rawText)),
                    'UTF-8'
                );
                $selectedProductId = isset($line['product_id']) ? (int) $line['product_id'] : null;
                $suggestedProductId = isset($line['suggested_product_id']) ? (int) $line['suggested_product_id'] : null;
                $wasCorrected = ! empty($line['was_corrected']) || ($suggestedProductId !== null && $suggestedProductId !== $selectedProductId);

                if ($normalized !== '' && $selectedProductId !== null && ($wasCorrected || ! empty($line['save_alias']))) {
                    ProductAlias::updateOrCreate(
                        [
                            'warehouse_id' => $warehouseId,
                            'normalized_alias' => $normalized,
                        ],
                        [
                            'raw_alias' => $rawText,
                            'product_id' => $selectedProductId,
                            'created_at' => now(),
                        ]
                    );
                }

                $auditLines[] = [
                    'raw_text' => $rawText,
                    'normalized_text' => $normalized,
                    'suggested_product_id' => $suggestedProductId,
                    'selected_product_id' => $selectedProductId,
                    'score' => $line['score'] ?? null,
                    'was_corrected' => $wasCorrected,
                ];
            }

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'ocr_verification',
                'target_type' => 'warehouse_purchases',
                'target_id' => $purchase->id,
                'reason' => 'Verifikasi & finalisasi nota OCR oleh Bos',
                'after_json' => ['lines' => $auditLines, 'photo_path' => $purchase->photo_path],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            if (! empty($data['draft_client_uuid'])) {
                OcrDraft::where('client_uuid', (string) $data['draft_client_uuid'])
                    ->update([
                        'status' => 'finalized',
                        'photo_path' => $purchase->photo_path,
                    ]);
            }

            return $purchase;
        });
    }
}
