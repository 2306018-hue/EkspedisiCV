<?php

namespace App\Services;

use App\Exceptions\DomainRuleException;
use App\Models\AuditLog;
use App\Models\Product;
use App\Models\StockMutation;
use App\Models\StockTransfer;
use App\Models\Trip;
use App\Models\TripVehicle;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class StockLedgerService
{
    public function __construct(
        private readonly ClientUuidResolverService $resolver,
        private readonly MovingAverageCostService $hppService,
    ) {}

    public function getVehicleStock(int $tripId, int $productId, int $vehicleId, bool $lock = false): int
    {
        $query = StockMutation::where('trip_id', $tripId)
            ->where('product_id', $productId)
            ->where('vehicle_id', $vehicleId);

        if ($lock) {
            $query->lockForUpdate();
        }

        $rows = $query->get(['direction', 'qty_pak']);
        $balance = 0;
        foreach ($rows as $row) {
            $balance += $row->direction === 'in' ? (int) $row->qty_pak : -(int) $row->qty_pak;
        }

        return $balance;
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    public function getFleetStockSummary(int $tripId, ?int $vehicleId = null, bool $includeModal = true): array
    {
        $tripVehicles = TripVehicle::with('vehicle')
            ->where('trip_id', $tripId)
            ->orderBy('deduction_priority')
            ->get();

        $products = Product::where('is_active', true)->orderBy('name')->get();

        $mutationsQuery = StockMutation::where('trip_id', $tripId);
        if ($vehicleId !== null) {
            $mutationsQuery->where('vehicle_id', $vehicleId);
        }
        $mutations = $mutationsQuery->get();

        $balances = [];
        $latestHpp = [];
        foreach ($mutations as $m) {
            $pid = (int) $m->product_id;
            $vid = (int) $m->vehicle_id;
            $balances[$pid][$vid] = ($balances[$pid][$vid] ?? 0) + ($m->direction === 'in' ? (int) $m->qty_pak : -(int) $m->qty_pak);
            if ($m->direction === 'in' && $m->unit_cost_pak !== null) {
                $latestHpp[$pid][$vid] = (int) $m->unit_cost_pak;
            }
        }

        $result = [];
        foreach ($products as $p) {
            $perVehicle = [];
            $totalPak = 0;
            foreach ($tripVehicles as $tv) {
                $vid = (int) $tv->vehicle_id;
                if ($vehicleId !== null && $vid !== $vehicleId) {
                    continue;
                }
                $qty = max(0, $balances[$p->id][$vid] ?? 0);
                $totalPak += $qty;
                $entry = [
                    'vehicle_id' => $vid,
                    'vehicle_code' => $tv->vehicle?->code,
                    'vehicle_name' => $tv->vehicle?->name,
                    'deduction_priority' => (int) $tv->deduction_priority,
                    'qty_pak' => $qty,
                ];
                if ($includeModal) {
                    $entry['hpp_pak'] = $latestHpp[$p->id][$vid] ?? (int) ($p->default_modal_pak ?? 0);
                }
                $perVehicle[] = $entry;
            }

            $item = [
                'product_id' => $p->id,
                'product_code' => $p->code,
                'product_name' => $p->name,
                'warehouse_id' => $p->warehouse_id,
                'pak_per_bal' => (int) $p->pak_per_bal,
                'pak_per_dus' => $p->pak_per_dus !== null ? (int) $p->pak_per_dus : null,
                'default_sell_price_pak' => (int) $p->default_sell_price_pak,
                'total_qty_pak' => $totalPak,
                'vehicles' => $perVehicle,
            ];
            if ($includeModal) {
                $item['default_modal_pak'] = (int) ($p->default_modal_pak ?? 0);
            }
            $result[] = $item;
        }

        return $result;
    }

    public function createTrip(User $actor, array $data, string $deviceId): Trip
    {
        return DB::transaction(function () use ($actor, $data, $deviceId): Trip {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = Trip::with('tripVehicles')->where('client_uuid', $clientUuid)->first();
            if ($existing) {
                return $existing;
            }

            $openTrip = Trip::whereIn('status', ['prep', 'active'])->first();
            if ($openTrip) {
                throw new DomainRuleException(
                    'Masih ada perjalanan aktif/persiapan ('.$openTrip->trip_code.'). Selesaikan terlebih dahulu sebelum membuat perjalanan baru.',
                    422,
                    'ACTIVE_TRIP_EXISTS'
                );
            }

            $vehicles = $data['vehicles'] ?? [];
            if (count($vehicles) === 0) {
                throw new DomainRuleException('Minimal pilih 1 armada mobil untuk perjalanan.', 422, 'NO_VEHICLES_SELECTED');
            }

            $tripCode = $data['trip_code'] ?? ('TRP-'.now()->format('Ymd-His').'-'.strtoupper(Str::random(3)));
            $trip = Trip::create([
                'client_uuid' => $clientUuid,
                'trip_code' => $tripCode,
                'status' => 'prep',
                'opening_cash' => (int) ($data['opening_cash'] ?? 0),
                'primary_device_id' => $data['primary_device_id'] ?? $deviceId,
                'created_by' => $actor->id,
            ]);

            $priority = 1;
            $selectedVehicleIds = [];
            foreach ($vehicles as $v) {
                $vehicle = $this->resolver->resolveVehicle(
                    isset($v['vehicle_id']) ? (int) $v['vehicle_id'] : null,
                    $v['vehicle_code'] ?? null
                );
                $selectedVehicleIds[] = $vehicle->id;
                TripVehicle::create([
                    'trip_id' => $trip->id,
                    'vehicle_id' => $vehicle->id,
                    'deduction_priority' => (int) ($v['deduction_priority'] ?? $priority),
                ]);
                $priority++;
            }

            // Carry-over previous trip remaining normal stock once into prep trip.
            $lastTrip = Trip::where('id', '<', $trip->id)->orderByDesc('id')->first();
            if ($lastTrip) {
                $prevRows = DB::table('stock_mutations')
                    ->select(
                        'product_id',
                        'vehicle_id',
                        DB::raw("SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END) AS saldo")
                    )
                    ->where('trip_id', $lastTrip->id)
                    ->whereIn('vehicle_id', $selectedVehicleIds)
                    ->groupBy('product_id', 'vehicle_id')
                    ->havingRaw('saldo > 0')
                    ->get();

                foreach ($prevRows as $row) {
                    $hpp = $this->hppService->getLatestUnitCostPak(
                        $lastTrip->id,
                        (int) $row->product_id,
                        (int) $row->vehicle_id
                    );
                    StockMutation::create([
                        'client_uuid' => (string) Str::uuid(),
                        'trip_id' => $trip->id,
                        'product_id' => (int) $row->product_id,
                        'vehicle_id' => (int) $row->vehicle_id,
                        'direction' => 'in',
                        'type' => 'carry_over',
                        'qty_pak' => (int) $row->saldo,
                        'unit_cost_pak' => $hpp,
                        'reference_type' => 'trip_carry_over',
                        'reference_id' => $lastTrip->id,
                        'reason' => 'Sisa stok normal dari '.$lastTrip->trip_code,
                        'created_by' => $actor->id,
                        'created_at' => now(),
                    ]);
                }
            }

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'trip_created',
                'target_type' => 'trips',
                'target_id' => $trip->id,
                'reason' => 'Membuat perjalanan baru status Persiapan',
                'after_json' => ['trip_code' => $trip->trip_code, 'opening_cash' => $trip->opening_cash],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $trip->load('tripVehicles.vehicle');
        });
    }

    public function updatePriorities(User $actor, Trip $trip, array $priorities, string $deviceId): Trip
    {
        return DB::transaction(function () use ($actor, $trip, $priorities, $deviceId): Trip {
            $lockedTrip = Trip::lockForUpdate()->findOrFail($trip->id);
            if ($lockedTrip->status === 'closed') {
                throw new DomainRuleException('Perjalanan sudah ditutup dan tidak dapat diubah.', 422, 'TRIP_CLOSED');
            }

            foreach ($priorities as $item) {
                $vehicle = $this->resolver->resolveVehicle(
                    isset($item['vehicle_id']) ? (int) $item['vehicle_id'] : null,
                    $item['vehicle_code'] ?? null
                );
                TripVehicle::where('trip_id', $lockedTrip->id)
                    ->where('vehicle_id', $vehicle->id)
                    ->update(['deduction_priority' => (int) $item['deduction_priority']]);
            }

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'trip_priority_updated',
                'target_type' => 'trips',
                'target_id' => $lockedTrip->id,
                'reason' => 'Memperbarui urutan prioritas pemotongan stok mobil',
                'after_json' => ['priorities' => $priorities],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $lockedTrip->load('tripVehicles.vehicle');
        });
    }

    public function activateTrip(User $actor, Trip $trip, ?string $primaryDeviceId, string $deviceId): Trip
    {
        return DB::transaction(function () use ($actor, $trip, $primaryDeviceId, $deviceId): Trip {
            $lockedTrip = Trip::lockForUpdate()->findOrFail($trip->id);
            if ($lockedTrip->status === 'active') {
                return $lockedTrip->load('tripVehicles.vehicle');
            }
            if ($lockedTrip->status === 'closed') {
                throw new DomainRuleException('Perjalanan yang sudah ditutup tidak dapat diaktifkan kembali.', 422, 'TRIP_CLOSED');
            }

            $totalLoadedPak = (int) StockMutation::where('trip_id', $lockedTrip->id)
                ->selectRaw("COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) as bal")
                ->value('bal');
            if ($totalLoadedPak <= 0) {
                throw new DomainRuleException(
                    'Belum ada barang dimuat ke mobil. Lakukan pembelian gudang / muat barang terlebih dahulu sebelum memulai perjalanan.',
                    422,
                    'EMPTY_TRIP_STOCK'
                );
            }

            $lockedTrip->update([
                'status' => 'active',
                'started_at' => $lockedTrip->started_at ?? now(),
                'primary_device_id' => $primaryDeviceId ?: ($lockedTrip->primary_device_id ?: $deviceId),
            ]);

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'trip_activated',
                'target_type' => 'trips',
                'target_id' => $lockedTrip->id,
                'reason' => 'Memulai perjalanan aktif di lapangan',
                'after_json' => ['primary_device_id' => $lockedTrip->primary_device_id],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $lockedTrip->load('tripVehicles.vehicle');
        });
    }

    public function transferStock(User $actor, array $data, string $deviceId): StockTransfer
    {
        return DB::transaction(function () use ($actor, $data): StockTransfer {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = StockTransfer::where('client_uuid', $clientUuid)->first();
            if ($existing) {
                return $existing;
            }

            $trip = $this->resolver->resolveTrip(
                isset($data['trip_id']) ? (int) $data['trip_id'] : null,
                $data['trip_client_uuid'] ?? null,
                true
            );
            if ($trip->status === 'closed') {
                throw new DomainRuleException('Perjalanan sudah ditutup. Pindah barang antar-mobil ditolak.', 422, 'TRIP_CLOSED');
            }

            $fromVehicle = $this->resolver->resolveVehicle(
                isset($data['from_vehicle_id']) ? (int) $data['from_vehicle_id'] : null,
                $data['from_vehicle_code'] ?? null
            );
            $toVehicle = $this->resolver->resolveVehicle(
                isset($data['to_vehicle_id']) ? (int) $data['to_vehicle_id'] : null,
                $data['to_vehicle_code'] ?? null
            );
            if ($fromVehicle->id === $toVehicle->id) {
                throw new DomainRuleException('Mobil asal dan mobil tujuan harus berbeda.', 422, 'SAME_VEHICLE_TRANSFER');
            }

            $product = $this->resolver->resolveProduct(
                isset($data['product_id']) ? (int) $data['product_id'] : null,
                $data['product_code'] ?? null
            );

            $qtyPak = (int) ($data['qty_pak'] ?? 0);
            if ($qtyPak <= 0) {
                throw new DomainRuleException('Jumlah pindah barang harus lebih dari 0 Pak.', 422, 'INVALID_QTY');
            }

            $sourceBalance = $this->getVehicleStock($trip->id, $product->id, $fromVehicle->id, true);
            if ($qtyPak > $sourceBalance) {
                throw new DomainRuleException(
                    "Stok {$product->name} di {$fromVehicle->name} hanya tersisa {$sourceBalance} Pak, tidak cukup untuk dipindah {$qtyPak} Pak.",
                    422,
                    'INSUFFICIENT_SOURCE_STOCK',
                    ['qty_pak' => ["Melebihi saldo mobil asal ({$sourceBalance} Pak)."]]
                );
            }

            $originHpp = $this->hppService->getLatestUnitCostPak($trip->id, $product->id, $fromVehicle->id);
            $destBalance = $this->getVehicleStock($trip->id, $product->id, $toVehicle->id, true);
            $destCurrentHpp = $this->hppService->getLatestUnitCostPak($trip->id, $product->id, $toVehicle->id);
            $destNewHpp = $this->hppService->computeWeightedCost($destBalance, $destCurrentHpp, $qtyPak, $originHpp);

            $transfer = StockTransfer::create([
                'client_uuid' => $clientUuid,
                'trip_id' => $trip->id,
                'from_vehicle_id' => $fromVehicle->id,
                'to_vehicle_id' => $toVehicle->id,
                'product_id' => $product->id,
                'qty_pak' => $qtyPak,
                'unit_cost_pak' => $originHpp,
                'notes' => $data['notes'] ?? null,
                'created_by' => $actor->id,
                'created_at' => now(),
            ]);

            StockMutation::create([
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $trip->id,
                'product_id' => $product->id,
                'vehicle_id' => $fromVehicle->id,
                'direction' => 'out',
                'type' => 'transfer_out',
                'qty_pak' => $qtyPak,
                'unit_cost_pak' => $originHpp,
                'reference_type' => 'stock_transfers',
                'reference_id' => $transfer->id,
                'reason' => 'Pindah ke '.$toVehicle->name,
                'created_by' => $actor->id,
                'created_at' => now(),
            ]);

            StockMutation::create([
                'client_uuid' => (string) Str::uuid(),
                'trip_id' => $trip->id,
                'product_id' => $product->id,
                'vehicle_id' => $toVehicle->id,
                'direction' => 'in',
                'type' => 'transfer_in',
                'qty_pak' => $qtyPak,
                'unit_cost_pak' => $destNewHpp,
                'reference_type' => 'stock_transfers',
                'reference_id' => $transfer->id,
                'reason' => 'Terima dari '.$fromVehicle->name,
                'created_by' => $actor->id,
                'created_at' => now(),
            ]);

            return $transfer;
        });
    }

    public function recordTransitDamage(User $actor, array $data, string $deviceId): StockMutation
    {
        return DB::transaction(function () use ($actor, $data, $deviceId): StockMutation {
            $clientUuid = $data['client_uuid'] ?? (string) Str::uuid();
            $existing = StockMutation::where('client_uuid', $clientUuid)->first();
            if ($existing) {
                return $existing;
            }

            $trip = $this->resolver->resolveTrip(
                isset($data['trip_id']) ? (int) $data['trip_id'] : null,
                $data['trip_client_uuid'] ?? null,
                true
            );
            if ($trip->status !== 'active') {
                throw new DomainRuleException('Barang rusak/susut di jalan hanya bisa dicatat saat perjalanan aktif.', 422, 'TRIP_NOT_ACTIVE');
            }

            $vehicle = $this->resolver->resolveVehicle(
                isset($data['vehicle_id']) ? (int) $data['vehicle_id'] : null,
                $data['vehicle_code'] ?? null
            );
            $product = $this->resolver->resolveProduct(
                isset($data['product_id']) ? (int) $data['product_id'] : null,
                $data['product_code'] ?? null
            );
            $qtyPak = (int) ($data['qty_pak'] ?? 0);
            $reason = trim((string) ($data['reason'] ?? ''));

            if ($qtyPak <= 0) {
                throw new DomainRuleException('Jumlah barang rusak/susut harus lebih dari 0 Pak.', 422, 'INVALID_QTY');
            }
            if ($reason === '') {
                throw new DomainRuleException('Alasan barang rusak/susut wajib diisi.', 422, 'REASON_REQUIRED');
            }

            $balance = $this->getVehicleStock($trip->id, $product->id, $vehicle->id, true);
            if ($qtyPak > $balance) {
                throw new DomainRuleException(
                    "Saldo {$product->name} di {$vehicle->name} hanya {$balance} Pak.",
                    422,
                    'INSUFFICIENT_VEHICLE_STOCK'
                );
            }

            $hpp = $this->hppService->getLatestUnitCostPak($trip->id, $product->id, $vehicle->id);

            $mutation = StockMutation::create([
                'client_uuid' => $clientUuid,
                'trip_id' => $trip->id,
                'product_id' => $product->id,
                'vehicle_id' => $vehicle->id,
                'direction' => 'out',
                'type' => 'transit_damage',
                'qty_pak' => $qtyPak,
                'unit_cost_pak' => $hpp,
                'reference_type' => 'transit_damage',
                'reference_id' => $trip->id,
                'reason' => $reason,
                'created_by' => $actor->id,
                'created_at' => now(),
            ]);

            AuditLog::create([
                'actor_id' => $actor->id,
                'action' => 'transit_damage',
                'target_type' => 'stock_mutations',
                'target_id' => $mutation->id,
                'reason' => $reason,
                'after_json' => [
                    'product_id' => $product->id,
                    'vehicle_id' => $vehicle->id,
                    'qty_pak' => $qtyPak,
                ],
                'device_id' => $deviceId,
                'created_at' => now(),
            ]);

            return $mutation;
        });
    }
}
