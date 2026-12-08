<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\PosCheckoutRequest;
use App\Http\Requests\ReviseInvoiceRequest;
use App\Http\Resources\InvoiceResource;
use App\Models\Invoice;
use App\Services\PosService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PosController extends Controller
{
    public function __construct(
        private readonly PosService $posService,
    ) {}

    public function createVisit(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'trip_id' => ['nullable', 'integer'],
            'trip_client_uuid' => ['nullable', 'string', 'max:36'],
            'store_id' => ['nullable', 'integer'],
            'store_client_uuid' => ['nullable', 'string', 'max:36'],
            'visit_mode' => ['required', 'in:new_sale,pay_receivable,bs_return_only'],
            'entry_method' => ['required', 'in:qr_scan,manual_code'],
            'manual_code_reason' => ['nullable', 'string', 'max:255'],
            'started_at' => ['nullable', 'date'],
        ]);

        $visit = $this->posService->createVisit($request->user(), $validated);

        return response()->json(['data' => $visit], 201);
    }

    public function checkout(PosCheckoutRequest $request): JsonResponse
    {
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $invoice = $this->posService->submitCheckout($request->user(), $request->validated(), $deviceId);

        return response()->json([
            'data' => (new InvoiceResource($invoice))->resolve($request),
            'message' => 'Nota penjualan berhasil diterbitkan.',
        ], 201);
    }

    public function standaloneBsReturn(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'trip_id' => ['nullable', 'integer'],
            'trip_client_uuid' => ['nullable', 'string', 'max:36'],
            'store_id' => ['nullable', 'integer'],
            'store_client_uuid' => ['nullable', 'string', 'max:36'],
            'visit_id' => ['nullable', 'integer'],
            'visit_client_uuid' => ['nullable', 'string', 'max:36'],
            'entry_method' => ['nullable', 'in:qr_scan,manual_code'],
            'manual_code_reason' => ['nullable', 'string', 'max:255'],
            'items' => ['required', 'array', 'min:1'],
        ]);

        $bsReturn = $this->posService->submitStandaloneBsReturn($request->user(), $validated);

        return response()->json([
            'data' => $bsReturn,
            'message' => 'Retur BS saja berhasil dicatat ke deposit toko.',
        ], 201);
    }

    public function indexInvoices(Request $request): JsonResponse
    {
        $query = Invoice::with(['store', 'items.allocations', 'payments'])
            ->orderByDesc('created_at')
            ->orderByDesc('id');

        if (is_numeric($request->query('trip_id'))) {
            $query->where('trip_id', (int) $request->query('trip_id'));
        }

        return response()->json([
            'data' => InvoiceResource::collection($query->get())->resolve($request),
        ]);
    }

    public function revise(ReviseInvoiceRequest $request, Invoice $invoice): JsonResponse
    {
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $revised = $this->posService->reviseInvoice($request->user(), $invoice, $request->validated(), $deviceId);

        return response()->json([
            'data' => (new InvoiceResource($revised))->resolve($request),
            'message' => 'Nota berhasil direvisi dan mutasi stok disesuaikan.',
        ]);
    }

    public function markPrinted(Invoice $invoice): JsonResponse
    {
        $invoice->update(['printed_at' => now()]);

        return response()->json([
            'data' => ['id' => $invoice->id, 'printed_at' => $invoice->printed_at?->toIso8601String()],
            'message' => 'Waktu cetak nota dicatat.',
        ]);
    }

    public function receivables(Request $request): JsonResponse
    {
        $query = Invoice::with('store')
            ->whereIn('payment_status', ['unpaid', 'partial'])
            ->orderBy('due_date')
            ->orderBy('id');

        if (is_numeric($request->query('store_id'))) {
            $query->where('store_id', (int) $request->query('store_id'));
        }

        return response()->json([
            'data' => InvoiceResource::collection($query->get())->resolve($request),
        ]);
    }

    public function payReceivable(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'trip_id' => ['nullable', 'integer'],
            'trip_client_uuid' => ['nullable', 'string', 'max:36'],
            'invoice_id' => ['nullable', 'integer'],
            'invoice_client_uuid' => ['nullable', 'string', 'max:36'],
            'method' => ['required', 'in:cash,bank_transfer'],
            'amount' => ['required', 'integer', 'min:1'],
            'cash_received' => ['nullable', 'integer', 'min:0'],
        ]);

        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $payment = $this->posService->payReceivable($request->user(), $validated, $deviceId);

        return response()->json([
            'data' => $payment,
            'message' => $payment->method === 'cash'
                ? 'Pembayaran tunai piutang berhasil dicatat.'
                : 'Transfer pelunasan piutang dicatat (Menunggu validasi Bos).',
        ], 201);
    }
}
