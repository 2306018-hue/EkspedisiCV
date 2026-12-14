<?php

namespace App\Services;

use App\Exceptions\DomainRuleException;
use App\Models\BsCategory;
use App\Models\IdempotencyKey;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Store;
use App\Models\StoreProductPrice;
use App\Models\User;
use App\Models\Vehicle;
use App\Models\Warehouse;
use Illuminate\Support\Carbon;
use Throwable;

class SyncService
{
    public function __construct(
        private readonly ClientUuidResolverService $resolver,
        private readonly StockLedgerService $stockLedger,
        private readonly WarehousePurchaseService $purchaseService,
        private readonly PosService $posService,
        private readonly FinanceClosingService $financeService,
    ) {}

    /**
     * @param  array<int, array<string, mixed>>  $operations
     * @return array<int, array<string, mixed>>
     */
    public function pushBatch(User $actor, array $operations, string $deviceId): array
    {
        $results = [];

        foreach ($operations as $op) {
            $clientUuid = trim((string) ($op['client_uuid'] ?? ''));
            $targetTable = trim((string) ($op['target_table'] ?? ''));
            $action = trim((string) ($op['operation'] ?? 'create'));
            $payload = is_array($op['payload'] ?? null) ? $op['payload'] : [];

            if ($clientUuid === '' || $targetTable === '') {
                $results[] = [
                    'client_uuid' => $clientUuid,
                    'target_table' => $targetTable,
                    'status' => 'failed',
                    'message' => 'client_uuid dan target_table wajib diisi.',
                ];

                continue;
            }

            $existingKey = IdempotencyKey::find($clientUuid);
            if ($existingKey) {
                $results[] = [
                    'client_uuid' => $clientUuid,
                    'target_table' => $targetTable,
                    'status' => 'synced',
                    'idempotent_replay' => true,
                    'server_id' => $existingKey->response_body_json['server_id'] ?? null,
                    'message' => 'Sudah tersimpan sebelumnya (anti-ganda).',
                ];

                continue;
            }

            try {
                $payload['client_uuid'] = $payload['client_uuid'] ?? $clientUuid;
                $serverId = $this->dispatchOperation($actor, $targetTable, $action, $payload, $deviceId);

                IdempotencyKey::firstOrCreate(
                    ['client_uuid' => $clientUuid],
                    [
                        'user_id' => $actor->id,
                        'device_id' => $deviceId,
                        'endpoint' => '/api/v1/sync/push:'.$targetTable,
                        'http_method' => 'POST',
                        'response_code' => 200,
                        'response_body_json' => ['server_id' => $serverId, 'target_table' => $targetTable],
                        'created_at' => now(),
                    ]
                );

                $results[] = [
                    'client_uuid' => $clientUuid,
                    'target_table' => $targetTable,
                    'status' => 'synced',
                    'idempotent_replay' => false,
                    'server_id' => $serverId,
                    'message' => 'Tersinkron ke server.',
                ];
            } catch (DomainRuleException $e) {
                $results[] = [
                    'client_uuid' => $clientUuid,
                    'target_table' => $targetTable,
                    'status' => 'failed',
                    'code' => $e->errorCode,
                    'message' => $e->getMessage(),
                ];
            } catch (Throwable $e) {
                $results[] = [
                    'client_uuid' => $clientUuid,
                    'target_table' => $targetTable,
                    'status' => 'failed',
                    'code' => 'SERVER_ERROR',
                    'message' => $e->getMessage(),
                ];
            }
        }

        return $results;
    }

    private function dispatchOperation(
        User $actor,
        string $targetTable,
        string $action,
        array $payload,
        string $deviceId
    ): ?int {
        return match ($targetTable) {
            'warehouses' => $this->syncWarehouse($actor, $payload),
            'products' => $this->syncProduct($actor, $payload),
            'bs_categories' => $this->syncBsCategory($actor, $payload),
            'vehicles' => $this->syncVehicle($actor, $payload),
            'stores' => $this->syncStore($payload),
            'store_product_prices' => $this->syncStoreSpecialPrice($actor, $payload),
            'trips' => $this->syncTrip($actor, $action, $payload, $deviceId),
            'warehouse_purchases' => $this->syncPurchase($actor, $payload, $deviceId),
            'stock_transfers' => $this->stockLedger->transferStock($actor, $payload, $deviceId)->id,
            'stock_mutations' => $this->stockLedger->recordTransitDamage($actor, $payload, $deviceId)->id,
            'store_visits' => $this->posService->createVisit($actor, $payload)->id,
            'invoices' => $this->syncInvoice($actor, $action, $payload, $deviceId),
            'bs_returns' => $this->posService->submitStandaloneBsReturn($actor, $payload)->id,
            'payments' => $this->syncPayment($actor, $action, $payload, $deviceId),
            'trip_expenses' => $this->financeService->recordExpense($actor, $payload)->id,
            'trip_closings' => $this->syncCloseTrip($actor, $payload, $deviceId),
            'product_aliases' => $this->syncProductAlias($actor, $payload),
            'ocr_drafts' => $this->syncOcrDraft($actor, $payload),
            default => throw new DomainRuleException("Target sinkronisasi '{$targetTable}' tidak dikenali.", 422, 'UNKNOWN_SYNC_TARGET'),
        };
    }

    private function syncWarehouse(User $actor, array $payload): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mengelola gudang pemasok.', 403, 'FORBIDDEN_ROLE');
        }
        $code = strtoupper(trim((string) ($payload['code'] ?? '')));
        if ($code === '') {
            throw new DomainRuleException('Kode gudang wajib diisi.', 422, 'INVALID_WAREHOUSE_CODE');
        }

        $warehouse = Warehouse::updateOrCreate(
            ['code' => $code],
            [
                'name' => (string) ($payload['name'] ?? $code),
                'address' => $payload['address'] ?? null,
                'phone' => $payload['phone'] ?? null,
                'is_active' => $payload['is_active'] ?? true,
            ]
        );

        return $warehouse->id;
    }

    private function syncProduct(User $actor, array $payload): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mengelola produk.', 403, 'FORBIDDEN_ROLE');
        }
        $code = strtoupper(trim((string) ($payload['code'] ?? '')));
        if ($code === '') {
            throw new DomainRuleException('Kode produk wajib diisi.', 422, 'INVALID_PRODUCT_CODE');
        }
        $warehouse = $this->resolver->resolveWarehouse(
            isset($payload['warehouse_id']) ? (int) $payload['warehouse_id'] : null,
            $payload['warehouse_code'] ?? null
        );

        $attrs = [
            'warehouse_id' => $warehouse->id,
            'name' => (string) ($payload['name'] ?? $code),
            'description' => $payload['description'] ?? null,
            'pak_per_bal' => max(1, (int) ($payload['pak_per_bal'] ?? 1)),
            'pak_per_dus' => isset($payload['pak_per_dus']) ? (int) $payload['pak_per_dus'] : null,
            'default_modal_pak' => max(0, (int) ($payload['default_modal_pak'] ?? 0)),
            'default_sell_price_pak' => max(1, (int) ($payload['default_sell_price_pak'] ?? 1)),
            'is_active' => $payload['is_active'] ?? true,
        ];
        if (array_key_exists('image_path', $payload)) {
            $attrs['image_path'] = $payload['image_path'];
        }

        $product = Product::updateOrCreate(['code' => $code], $attrs);

        return $product->id;
    }

    private function syncBsCategory(User $actor, array $payload): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mengelola kategori BS.', 403, 'FORBIDDEN_ROLE');
        }
        $code = strtoupper(trim((string) ($payload['code'] ?? '')));
        if ($code === '') {
            throw new DomainRuleException('Kode kategori BS wajib diisi.', 422, 'INVALID_BS_CODE');
        }

        $defaultWhId = null;
        if (! empty($payload['default_warehouse_code']) || ! empty($payload['default_warehouse_id'])) {
            $defaultWhId = $this->resolver->resolveWarehouse(
                isset($payload['default_warehouse_id']) ? (int) $payload['default_warehouse_id'] : null,
                $payload['default_warehouse_code'] ?? null
            )->id;
        }

        $cat = BsCategory::updateOrCreate(
            ['code' => $code],
            [
                'name' => (string) ($payload['name'] ?? $code),
                'default_warehouse_id' => $defaultWhId,
                'deduction_value' => max(0, (int) ($payload['deduction_value'] ?? 0)),
                'is_active' => $payload['is_active'] ?? true,
            ]
        );

        return $cat->id;
    }

    private function syncVehicle(User $actor, array $payload): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mengelola armada mobil.', 403, 'FORBIDDEN_ROLE');
        }
        $code = strtoupper(trim((string) ($payload['code'] ?? '')));
        if ($code === '') {
            throw new DomainRuleException('Kode armada wajib diisi.', 422, 'INVALID_VEHICLE_CODE');
        }

        $vehicle = Vehicle::updateOrCreate(
            ['code' => $code],
            [
                'name' => (string) ($payload['name'] ?? $code),
                'plate_number' => $payload['plate_number'] ?? null,
                'vehicle_type' => (string) ($payload['vehicle_type'] ?? 'Box'),
                'is_active' => $payload['is_active'] ?? true,
            ]
        );

        return $vehicle->id;
    }

    private function syncStore(array $payload): int
    {
        if (! empty($payload['client_uuid'])) {
            $store = Store::where('client_uuid', $payload['client_uuid'])->first();
            if ($store) {
                $store->update(array_filter([
                    'name' => $payload['name'] ?? null,
                    'owner_name' => $payload['owner_name'] ?? null,
                    'phone' => $payload['phone'] ?? null,
                    'address' => $payload['address'] ?? null,
                    'is_active' => $payload['is_active'] ?? null,
                ], fn ($v) => $v !== null));

                return $store->id;
            }
        }

        return $this->posService->syncOrCreateStore($payload)->id;
    }

    private function syncStoreSpecialPrice(User $actor, array $payload): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mengubah harga khusus toko.', 403, 'FORBIDDEN_ROLE');
        }
        $store = $this->resolver->resolveStore(
            isset($payload['store_id']) ? (int) $payload['store_id'] : null,
            $payload['store_client_uuid'] ?? null
        );
        $product = $this->resolver->resolveProduct(
            isset($payload['product_id']) ? (int) $payload['product_id'] : null,
            $payload['product_code'] ?? null
        );

        if (($payload['action'] ?? '') === 'delete' || ($payload['sell_price_pak'] ?? null) === null) {
            StoreProductPrice::where('store_id', $store->id)->where('product_id', $product->id)->delete();

            return $store->id;
        }

        $record = StoreProductPrice::updateOrCreate(
            ['store_id' => $store->id, 'product_id' => $product->id],
            ['sell_price_pak' => max(0, (int) $payload['sell_price_pak'])]
        );

        return $record->id;
    }

    private function syncTrip(User $actor, string $action, array $payload, string $deviceId): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mengelola siklus perjalanan.', 403, 'FORBIDDEN_ROLE');
        }
        if ($action === 'activate') {
            $trip = $this->resolver->resolveTrip(
                isset($payload['trip_id']) ? (int) $payload['trip_id'] : null,
                $payload['trip_client_uuid'] ?? $payload['client_uuid'] ?? null
            );

            return $this->stockLedger->activateTrip($actor, $trip, $payload['primary_device_id'] ?? null, $deviceId)->id;
        }
        if ($action === 'priorities') {
            $trip = $this->resolver->resolveTrip(
                isset($payload['trip_id']) ? (int) $payload['trip_id'] : null,
                $payload['trip_client_uuid'] ?? $payload['client_uuid'] ?? null
            );

            return $this->stockLedger->updatePriorities($actor, $trip, $payload['priorities'] ?? [], $deviceId)->id;
        }
        if ($action === 'handover') {
            $trip = $this->resolver->resolveTrip(
                isset($payload['trip_id']) ? (int) $payload['trip_id'] : null,
                $payload['trip_client_uuid'] ?? $payload['client_uuid'] ?? null
            );

            return $this->financeService->handoverPrimaryDevice($actor, $trip, $payload, $deviceId)->id;
        }

        return $this->stockLedger->createTrip($actor, $payload, $deviceId)->id;
    }

    private function syncPurchase(User $actor, array $payload, string $deviceId): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mencatat pembelian gudang.', 403, 'FORBIDDEN_ROLE');
        }

        return $this->purchaseService->recordPurchase($actor, $payload, $deviceId)->id;
    }

    private function syncInvoice(User $actor, string $action, array $payload, string $deviceId): int
    {
        if ($action === 'revise') {
            $invoice = $this->resolver->resolveInvoice(
                isset($payload['invoice_id']) ? (int) $payload['invoice_id'] : null,
                $payload['invoice_client_uuid'] ?? $payload['client_uuid'] ?? null
            );

            return $this->posService->reviseInvoice($actor, $invoice, $payload, $deviceId)->id;
        }

        return $this->posService->submitCheckout($actor, $payload, $deviceId)->id;
    }

    private function syncPayment(User $actor, string $action, array $payload, string $deviceId): int
    {
        if ($action === 'validate') {
            if (! $actor->isBos()) {
                throw new DomainRuleException('Hanya Bos yang dapat memvalidasi transfer bank.', 403, 'FORBIDDEN_ROLE');
            }
            $payment = $this->resolver->resolvePayment(
                isset($payload['payment_id']) ? (int) $payload['payment_id'] : null,
                $payload['payment_client_uuid'] ?? $payload['client_uuid'] ?? null
            );

            return $this->financeService->validateBankTransfer($actor, $payment, $payload, $deviceId)->id;
        }

        return $this->posService->payReceivable($actor, $payload, $deviceId)->id;
    }

    private function syncCloseTrip(User $actor, array $payload, string $deviceId): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat menutup perjalanan.', 403, 'FORBIDDEN_ROLE');
        }
        $trip = $this->resolver->resolveTrip(
            isset($payload['trip_id']) ? (int) $payload['trip_id'] : null,
            $payload['trip_client_uuid'] ?? null
        );

        return $this->financeService->closeTrip($actor, $trip, $payload, $deviceId)->id;
    }

    private function syncProductAlias(User $actor, array $payload): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat mengelola kamus alias.', 403, 'FORBIDDEN_ROLE');
        }
        $warehouse = $this->resolver->resolveWarehouse(
            isset($payload['warehouse_id']) ? (int) $payload['warehouse_id'] : null,
            $payload['warehouse_code'] ?? null
        );
        $product = $this->resolver->resolveProduct(
            isset($payload['product_id']) ? (int) $payload['product_id'] : null,
            $payload['product_code'] ?? null
        );
        $raw = trim((string) ($payload['raw_alias'] ?? ''));
        $norm = mb_strtolower(trim((string) preg_replace('/\s+/u', ' ', $raw)), 'UTF-8');

        $alias = ProductAlias::updateOrCreate(
            ['warehouse_id' => $warehouse->id, 'normalized_alias' => $norm],
            ['raw_alias' => $raw, 'product_id' => $product->id, 'created_at' => Carbon::now()]
        );

        return $alias->id;
    }

    private function syncOcrDraft(User $actor, array $payload): int
    {
        if (! $actor->isBos()) {
            throw new DomainRuleException('Hanya Bos yang dapat menyimpan draf OCR.', 403, 'FORBIDDEN_ROLE');
        }

        return $this->purchaseService->saveOcrDraft($actor, $payload)->id;
    }
}
