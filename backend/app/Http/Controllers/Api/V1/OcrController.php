<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\StorePurchaseRequest;
use App\Models\ProductAlias;
use App\Models\Warehouse;
use App\Services\WarehousePurchaseService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class OcrController extends Controller
{
    public function __construct(
        private readonly WarehousePurchaseService $purchaseService,
    ) {}

    public function uploadPhoto(Request $request): JsonResponse
    {
        $request->validate([
            'photo' => [
                'required',
                'file',
                'image',
                'mimes:jpg,jpeg,png,webp',
                'mimetypes:image/jpeg,image/png,image/webp',
                'max:5120',
            ],
        ], [
            'photo.required' => 'File foto nota OCR wajib disertakan.',
            'photo.image' => 'File yang diunggah harus berupa gambar yang sah.',
            'photo.mimes' => 'Format foto nota harus JPG, PNG, atau WebP.',
            'photo.mimetypes' => 'Tipe MIME foto nota tidak valid.',
            'photo.max' => 'Ukuran foto nota OCR maksimal 5 MB.',
        ]);

        $uploaded = $this->purchaseService->uploadOcrPhoto($request->file('photo'));

        return response()->json([
            'data' => $uploaded,
            'message' => 'Foto arsip nota OCR berhasil diunggah.',
        ], 201);
    }

    public function storeDraft(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'trip_id' => ['nullable', 'integer'],
            'trip_client_uuid' => ['nullable', 'string', 'max:36'],
            'warehouse_id' => ['nullable', 'integer'],
            'warehouse_code' => ['nullable', 'string', 'max:50'],
            'invoice_no' => ['nullable', 'string', 'max:80'],
            'photo_path' => ['nullable', 'string', 'max:255'],
            'raw_ocr_text' => ['required', 'string'],
            'items_json' => ['required', 'array'],
            'status' => ['nullable', 'in:draft,finalized'],
        ]);

        $draft = $this->purchaseService->saveOcrDraft($request->user(), $validated);

        return response()->json([
            'data' => $draft,
            'message' => 'Draf OCR berhasil disimpan.',
        ], 201);
    }

    public function finalize(StorePurchaseRequest $request): JsonResponse
    {
        $extra = $request->validate([
            'photo_path' => ['required', 'string', 'max:255'],
            'draft_client_uuid' => ['nullable', 'string', 'max:36'],
            'verification_lines' => ['nullable', 'array'],
        ], [
            'photo_path.required' => 'Arsip foto nota OCR wajib diunggah secara daring sebelum finalisasi stok (TC-25).',
        ]);

        $payload = array_merge($request->validated(), $extra);
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $purchase = $this->purchaseService->finalizeOcrPurchase($request->user(), $payload, $deviceId);

        return response()->json([
            'data' => $purchase,
            'message' => 'Nota OCR berhasil difinalisasi ke stok gudang & armada.',
        ], 201);
    }

    public function listAliases(Warehouse $warehouse): JsonResponse
    {
        $aliases = ProductAlias::with('product:id,code,name')
            ->where('warehouse_id', $warehouse->id)
            ->orderBy('raw_alias')
            ->get();

        return response()->json(['data' => $aliases]);
    }

    public function storeAlias(Request $request, Warehouse $warehouse): JsonResponse
    {
        $validated = $request->validate([
            'raw_alias' => ['required', 'string', 'max:255'],
            'product_id' => ['required', 'exists:products,id'],
        ]);

        $norm = mb_strtolower(
            trim((string) preg_replace('/\s+/u', ' ', $validated['raw_alias'])),
            'UTF-8'
        );

        $alias = ProductAlias::updateOrCreate(
            ['warehouse_id' => $warehouse->id, 'normalized_alias' => $norm],
            [
                'raw_alias' => trim($validated['raw_alias']),
                'product_id' => $validated['product_id'],
                'created_at' => now(),
            ]
        );

        return response()->json([
            'data' => $alias->load('product:id,code,name'),
            'message' => 'Kamus alias gudang berhasil disimpan.',
        ], 201);
    }

    public function deleteAlias(ProductAlias $alias): JsonResponse
    {
        $alias->delete();

        return response()->json([
            'data' => null,
            'message' => 'Alias produk dihapus.',
        ]);
    }
}
