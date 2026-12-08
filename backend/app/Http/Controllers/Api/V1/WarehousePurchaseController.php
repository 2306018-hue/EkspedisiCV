<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\StorePurchaseRequest;
use App\Models\Warehouse;
use App\Models\WarehousePurchase;
use App\Services\WarehousePurchaseService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class WarehousePurchaseController extends Controller
{
    public function __construct(
        private readonly WarehousePurchaseService $purchaseService,
    ) {}

    public function checkObligations(Warehouse $warehouse): JsonResponse
    {
        return response()->json([
            'data' => $this->purchaseService->checkObligations($warehouse->id),
        ]);
    }

    public function index(Request $request): JsonResponse
    {
        $tripId = $request->query('trip_id');
        $query = WarehousePurchase::with(['warehouse:id,code,name', 'items.product:id,code,name', 'items.vehicle:id,code,name'])
            ->orderByDesc('purchased_at')
            ->orderByDesc('id');

        if (is_numeric($tripId)) {
            $query->where('trip_id', (int) $tripId);
        }

        return response()->json(['data' => $query->get()]);
    }

    public function store(StorePurchaseRequest $request): JsonResponse
    {
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $purchase = $this->purchaseService->recordPurchase($request->user(), $request->validated(), $deviceId);

        return response()->json([
            'data' => $purchase,
            'message' => 'Pembelian gudang berhasil disimpan dan masuk stok mobil.',
        ], 201);
    }
}
