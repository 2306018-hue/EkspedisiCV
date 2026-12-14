<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductResource;
use App\Http\Resources\StoreResource;
use App\Http\Resources\TripResource;
use App\Models\BsCategory;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Store;
use App\Models\StoreProductPrice;
use App\Models\Trip;
use App\Models\Vehicle;
use App\Models\Warehouse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class MasterController extends Controller
{
    public function bootstrap(Request $request): JsonResponse
    {
        $user = $request->user();
        $isBos = $user?->isBos() ?? false;

        $activeTrip = Trip::with('tripVehicles.vehicle')
            ->whereIn('status', ['prep', 'active'])
            ->latest('id')
            ->first();

        $data = [
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'role' => $user->role,
                'is_active' => (bool) $user->is_active,
            ],
            'warehouses' => Warehouse::orderBy('name')->get(),
            'products' => ProductResource::collection(Product::orderBy('name')->get())->resolve($request),
            'bs_categories' => BsCategory::orderBy('name')->get(),
            'vehicles' => Vehicle::orderBy('code')->get(),
            'stores' => StoreResource::collection(Store::orderBy('name')->get())->resolve($request),
            'store_product_prices' => StoreProductPrice::all(),
            'current_trip' => $activeTrip ? (new TripResource($activeTrip))->resolve($request) : null,
        ];

        if ($isBos) {
            $data['product_aliases'] = ProductAlias::all();
        }

        return response()->json([
            'data' => $data,
            'message' => 'Sinkronisasi data awal berhasil.',
        ]);
    }

    public function listWarehouses(): JsonResponse
    {
        return response()->json(['data' => Warehouse::orderBy('name')->get()]);
    }

    public function storeWarehouse(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:50', 'unique:warehouses,code'],
            'name' => ['required', 'string', 'max:255'],
            'address' => ['nullable', 'string'],
            'phone' => ['nullable', 'string', 'max:50'],
            'payable_balance' => ['nullable', 'integer', 'min:0'],
            'is_active' => ['nullable', 'boolean'],
        ]);

        $warehouse = Warehouse::create($validated);

        return response()->json(['data' => $warehouse, 'message' => 'Gudang berhasil ditambahkan.'], 201);
    }

    public function updateWarehouse(Request $request, Warehouse $warehouse): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['sometimes', 'string', 'max:50', 'unique:warehouses,code,'.$warehouse->id],
            'name' => ['sometimes', 'string', 'max:255'],
            'address' => ['nullable', 'string'],
            'phone' => ['nullable', 'string', 'max:50'],
            'payable_balance' => ['nullable', 'integer', 'min:0'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $warehouse->update($validated);

        return response()->json(['data' => $warehouse, 'message' => 'Data gudang berhasil diperbarui.']);
    }

    public function listProducts(Request $request): JsonResponse
    {
        $products = Product::orderBy('name')->get();

        return response()->json([
            'data' => ProductResource::collection($products)->resolve($request),
        ]);
    }

    public function storeProduct(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'warehouse_id' => ['required', 'exists:warehouses,id'],
            'code' => ['required', 'string', 'max:50', 'unique:products,code'],
            'name' => ['required', 'string', 'max:255'],
            'description' => ['nullable', 'string'],
            'pak_per_bal' => ['required', 'integer', 'min:1'],
            'pak_per_dus' => ['nullable', 'integer', 'min:1'],
            'default_modal_pak' => ['required', 'integer', 'min:0'],
            'default_sell_price_pak' => ['required', 'integer', 'min:0'],
            'image_path' => ['nullable', 'string', 'max:255'],
            'is_active' => ['nullable', 'boolean'],
        ]);

        $product = Product::create($validated);

        return response()->json([
            'data' => (new ProductResource($product))->resolve($request),
            'message' => 'Produk berhasil ditambahkan.',
        ], 201);
    }

    public function updateProduct(Request $request, Product $product): JsonResponse
    {
        $validated = $request->validate([
            'warehouse_id' => ['sometimes', 'exists:warehouses,id'],
            'code' => ['sometimes', 'string', 'max:50', 'unique:products,code,'.$product->id],
            'name' => ['sometimes', 'string', 'max:255'],
            'description' => ['nullable', 'string'],
            'pak_per_bal' => ['sometimes', 'integer', 'min:1'],
            'pak_per_dus' => ['nullable', 'integer', 'min:1'],
            'default_modal_pak' => ['sometimes', 'integer', 'min:0'],
            'default_sell_price_pak' => ['sometimes', 'integer', 'min:0'],
            'image_path' => ['nullable', 'string', 'max:255'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $product->update($validated);

        return response()->json([
            'data' => (new ProductResource($product))->resolve($request),
            'message' => 'Produk berhasil diperbarui.',
        ]);
    }

    public function uploadProductPhoto(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'product_id' => ['nullable', 'integer'],
            'product_code' => ['nullable', 'string', 'max:50'],
            'photo' => [
                'required',
                'file',
                'image',
                'mimes:jpg,jpeg,png,webp',
                'mimetypes:image/jpeg,image/png,image/webp',
                'max:3072',
            ],
        ], [
            'photo.required' => 'File foto produk wajib disertakan.',
            'photo.image' => 'File harus berupa gambar yang sah.',
            'photo.mimes' => 'Format foto produk harus JPG, PNG, atau WebP.',
            'photo.mimetypes' => 'Tipe MIME foto produk tidak valid.',
            'photo.max' => 'Ukuran foto produk maksimal 3 MB.',
        ]);

        $product = null;
        if (! empty($validated['product_code'])) {
            $product = Product::where('code', strtoupper(trim((string) $validated['product_code'])))->first();
        }
        if (! $product && ! empty($validated['product_id'])) {
            $product = Product::find((int) $validated['product_id']);
        }
        if (! $product) {
            return response()->json([
                'message' => 'Produk tidak ditemukan untuk unggah foto.',
                'code' => 'PRODUCT_NOT_FOUND',
            ], 404);
        }

        $photo = $request->file('photo');
        $ext = strtolower($photo->guessExtension() ?: $photo->extension() ?: 'jpg');
        if (! in_array($ext, ['jpg', 'jpeg', 'png', 'webp'], true)) {
            $ext = 'jpg';
        }
        $safeName = Str::random(40).'.'.$ext;
        $newPath = (string) $photo->storeAs('products', $safeName, 'public');

        if (! empty($product->image_path) && $product->image_path !== $newPath) {
            Storage::disk('public')->delete($product->image_path);
        }

        $product->update(['image_path' => $newPath]);

        return response()->json([
            'data' => [
                'image_path' => $newPath,
                'image_url' => asset('storage/'.$newPath),
            ],
            'message' => 'Foto produk berhasil diunggah.',
        ], 201);
    }

    public function listBsCategories(): JsonResponse
    {
        return response()->json(['data' => BsCategory::orderBy('name')->get()]);
    }

    public function storeBsCategory(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:50', 'unique:bs_categories,code'],
            'name' => ['required', 'string', 'max:255'],
            'default_warehouse_id' => ['nullable', 'exists:warehouses,id'],
            'deduction_value' => ['required', 'integer', 'min:0'],
            'is_active' => ['nullable', 'boolean'],
        ], [
            'deduction_value.min' => 'Nilai potongan BS tidak boleh negatif.',
        ]);

        $category = BsCategory::create($validated);

        return response()->json(['data' => $category, 'message' => 'Kategori BS berhasil ditambahkan.'], 201);
    }

    public function updateBsCategory(Request $request, BsCategory $bsCategory): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['sometimes', 'string', 'max:50', 'unique:bs_categories,code,'.$bsCategory->id],
            'name' => ['sometimes', 'string', 'max:255'],
            'default_warehouse_id' => ['nullable', 'exists:warehouses,id'],
            'deduction_value' => ['sometimes', 'integer', 'min:0'],
            'is_active' => ['sometimes', 'boolean'],
        ], [
            'deduction_value.min' => 'Nilai potongan BS tidak boleh negatif.',
        ]);

        $bsCategory->update($validated);

        return response()->json(['data' => $bsCategory, 'message' => 'Kategori BS berhasil diperbarui.']);
    }

    public function listVehicles(): JsonResponse
    {
        return response()->json(['data' => Vehicle::orderBy('code')->get()]);
    }

    public function storeVehicle(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:50', 'unique:vehicles,code'],
            'name' => ['required', 'string', 'max:255'],
            'plate_number' => ['nullable', 'string', 'max:50', 'unique:vehicles,plate_number'],
            'vehicle_type' => ['nullable', 'string', 'max:80'],
            'is_active' => ['nullable', 'boolean'],
        ], [
            'code.unique' => 'Kode mobil sudah digunakan oleh armada lain.',
            'plate_number.unique' => 'Nomor polisi sudah terdaftar pada armada lain.',
        ]);

        $vehicle = Vehicle::create($validated);

        return response()->json(['data' => $vehicle, 'message' => 'Armada mobil berhasil ditambahkan.'], 201);
    }

    public function updateVehicle(Request $request, Vehicle $vehicle): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['sometimes', 'string', 'max:50', 'unique:vehicles,code,'.$vehicle->id],
            'name' => ['sometimes', 'string', 'max:255'],
            'plate_number' => ['nullable', 'string', 'max:50', 'unique:vehicles,plate_number,'.$vehicle->id],
            'vehicle_type' => ['sometimes', 'string', 'max:80'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $vehicle->update($validated);

        return response()->json(['data' => $vehicle, 'message' => 'Armada mobil berhasil diperbarui.']);
    }
}
