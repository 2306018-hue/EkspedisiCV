<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\CreateTripRequest;
use App\Http\Requests\RecordTransferRequest;
use App\Http\Resources\TripResource;
use App\Models\Trip;
use App\Services\StockLedgerService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TripController extends Controller
{
    public function __construct(
        private readonly StockLedgerService $stockLedger,
    ) {}

    public function current(Request $request): JsonResponse
    {
        $trip = Trip::with('tripVehicles.vehicle')
            ->whereIn('status', ['prep', 'active'])
            ->latest('id')
            ->first();

        return response()->json([
            'data' => $trip ? (new TripResource($trip))->resolve($request) : null,
        ]);
    }

    public function store(CreateTripRequest $request): JsonResponse
    {
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $trip = $this->stockLedger->createTrip($request->user(), $request->validated(), $deviceId);

        return response()->json([
            'data' => (new TripResource($trip))->resolve($request),
            'message' => 'Perjalanan baru dibuat (Fase Persiapan).',
        ], 201);
    }

    public function updatePriorities(Request $request, Trip $trip): JsonResponse
    {
        $validated = $request->validate([
            'priorities' => ['required', 'array', 'min:1'],
            'priorities.*.vehicle_id' => ['required', 'integer'],
            'priorities.*.deduction_priority' => ['required', 'integer', 'min:1'],
        ]);

        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $updated = $this->stockLedger->updatePriorities($request->user(), $trip, $validated['priorities'], $deviceId);

        return response()->json([
            'data' => (new TripResource($updated))->resolve($request),
            'message' => 'Urutan prioritas pemotongan stok diperbarui.',
        ]);
    }

    public function activate(Request $request, Trip $trip): JsonResponse
    {
        $validated = $request->validate([
            'primary_device_id' => ['nullable', 'string', 'max:100'],
        ]);
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $activated = $this->stockLedger->activateTrip(
            $request->user(),
            $trip,
            $validated['primary_device_id'] ?? null,
            $deviceId
        );

        return response()->json([
            'data' => (new TripResource($activated))->resolve($request),
            'message' => 'Perjalanan aktif dimulai.',
        ]);
    }

    public function fleetStock(Request $request, Trip $trip): JsonResponse
    {
        $vehicleId = $request->query('vehicle_id');
        $isBos = $request->user()?->isBos() ?? false;

        $stock = $this->stockLedger->getFleetStockSummary(
            $trip->id,
            is_numeric($vehicleId) ? (int) $vehicleId : null,
            $isBos
        );

        return response()->json(['data' => $stock]);
    }

    public function transfer(RecordTransferRequest $request): JsonResponse
    {
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $transfer = $this->stockLedger->transferStock($request->user(), $request->validated(), $deviceId);

        return response()->json([
            'data' => $transfer,
            'message' => 'Pindah barang antar-mobil berhasil dicatat.',
        ], 201);
    }

    public function transitDamage(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'trip_id' => ['nullable', 'integer'],
            'trip_client_uuid' => ['nullable', 'string', 'max:36'],
            'vehicle_id' => ['nullable', 'integer'],
            'vehicle_code' => ['nullable', 'string', 'max:50'],
            'product_id' => ['nullable', 'integer'],
            'product_code' => ['nullable', 'string', 'max:50'],
            'qty_pak' => ['required', 'integer', 'min:1'],
            'reason' => ['required', 'string', 'max:500'],
        ], [
            'reason.required' => 'Alasan barang rusak/susut wajib diisi.',
        ]);

        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $mutation = $this->stockLedger->recordTransitDamage($request->user(), $validated, $deviceId);

        return response()->json([
            'data' => $mutation,
            'message' => 'Barang rusak/susut di mobil berhasil dicatat.',
        ], 201);
    }
}
