<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\StoreResource;
use App\Models\Store;
use App\Models\StoreProductPrice;
use App\Services\PosService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class StoreController extends Controller
{
    public function __construct(
        private readonly PosService $posService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $stores = Store::orderBy('name')->get();

        return response()->json([
            'data' => StoreResource::collection($stores)->resolve($request),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'code' => ['nullable', 'string', 'max:50'],
            'qr_token' => ['nullable', 'string', 'max:100'],
            'name' => ['required', 'string', 'max:255'],
            'owner_name' => ['nullable', 'string', 'max:255'],
            'phone' => ['nullable', 'string', 'max:50'],
            'address' => ['nullable', 'string'],
        ]);

        $store = $this->posService->syncOrCreateStore($validated);

        return response()->json([
            'data' => (new StoreResource($store))->resolve($request),
            'message' => 'Data toko berhasil disimpan.',
        ], 201);
    }

    public function update(Request $request, Store $store): JsonResponse
    {
        $validated = $request->validate([
            'name' => ['sometimes', 'string', 'max:255'],
            'owner_name' => ['nullable', 'string', 'max:255'],
            'phone' => ['nullable', 'string', 'max:50'],
            'address' => ['nullable', 'string'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $store->update($validated);

        return response()->json([
            'data' => (new StoreResource($store))->resolve($request),
            'message' => 'Data toko berhasil diperbarui.',
        ]);
    }

    public function condition(Store $store): JsonResponse
    {
        return response()->json([
            'data' => $this->posService->getStoreCondition($store),
        ]);
    }

    public function specialPrices(Store $store): JsonResponse
    {
        $prices = StoreProductPrice::with('product:id,code,name,default_sell_price_pak')
            ->where('store_id', $store->id)
            ->get();

        return response()->json(['data' => $prices]);
    }

    public function upsertSpecialPrice(Request $request, Store $store): JsonResponse
    {
        $validated = $request->validate([
            'product_id' => ['required', 'exists:products,id'],
            'sell_price_pak' => ['required', 'integer', 'min:0'],
        ]);

        $price = StoreProductPrice::updateOrCreate(
            ['store_id' => $store->id, 'product_id' => $validated['product_id']],
            ['sell_price_pak' => $validated['sell_price_pak']]
        );

        return response()->json([
            'data' => $price,
            'message' => 'Harga khusus toko berhasil disimpan.',
        ]);
    }

    public function deleteSpecialPrice(Store $store, int $productId): JsonResponse
    {
        StoreProductPrice::where('store_id', $store->id)
            ->where('product_id', $productId)
            ->delete();

        return response()->json([
            'data' => null,
            'message' => 'Harga khusus toko dihapus.',
        ]);
    }
}
