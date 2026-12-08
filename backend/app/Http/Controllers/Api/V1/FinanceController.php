<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\ValidateTransferRequest;
use App\Http\Resources\TripResource;
use App\Models\AuditLog;
use App\Models\Payment;
use App\Models\Trip;
use App\Models\TripExpense;
use App\Services\FinanceClosingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class FinanceController extends Controller
{
    public function __construct(
        private readonly FinanceClosingService $financeService,
    ) {}

    public function listExpenses(Request $request): JsonResponse
    {
        $query = TripExpense::orderByDesc('created_at');
        if (is_numeric($request->query('trip_id'))) {
            $query->where('trip_id', (int) $request->query('trip_id'));
        }

        return response()->json(['data' => $query->get()]);
    }

    public function storeExpense(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'trip_id' => ['nullable', 'integer'],
            'trip_client_uuid' => ['nullable', 'string', 'max:36'],
            'category' => ['required', 'string', 'max:80'],
            'description' => ['required', 'string', 'max:255'],
            'amount' => ['required', 'integer', 'min:1'],
        ]);

        $expense = $this->financeService->recordExpense($request->user(), $validated);

        return response()->json([
            'data' => $expense,
            'message' => 'Biaya operasional jalan berhasil dicatat.',
        ], 201);
    }

    public function listBankTransfers(Request $request): JsonResponse
    {
        $status = $request->query('status');
        $query = Payment::with(['store:id,code,name', 'invoice:id,invoice_no,net_payable,paid_amount'])
            ->where('method', 'bank_transfer')
            ->orderByDesc('created_at');

        if (in_array($status, ['pending', 'confirmed', 'rejected'], true)) {
            $query->where('validation_status', $status);
        }

        return response()->json(['data' => $query->get()]);
    }

    public function validateTransfer(ValidateTransferRequest $request, Payment $payment): JsonResponse
    {
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $updated = $this->financeService->validateBankTransfer(
            $request->user(),
            $payment,
            $request->validated(),
            $deviceId
        );

        return response()->json([
            'data' => $updated,
            'message' => $updated->validation_status === 'confirmed'
                ? 'Transfer bank berhasil disetujui.'
                : 'Transfer bank ditolak.',
        ]);
    }

    public function tripSummary(Request $request, Trip $trip): JsonResponse
    {
        $includeFinancials = $request->user()?->isBos() ?? false;

        return response()->json([
            'data' => $this->financeService->computeTripSummary($trip, $includeFinancials),
        ]);
    }

    public function closeTrip(Request $request, Trip $trip): JsonResponse
    {
        $validated = $request->validate([
            'client_uuid' => ['nullable', 'string', 'max:36'],
            'crew_commission' => ['nullable', 'integer', 'min:0'],
            'reconciliation_note' => ['nullable', 'string', 'max:1000'],
        ]);

        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $closing = $this->financeService->closeTrip($request->user(), $trip, $validated, $deviceId);

        return response()->json([
            'data' => $closing,
            'message' => 'Perjalanan resmi ditutup dan dikunci permanen.',
        ]);
    }

    public function handoverDevice(Request $request, Trip $trip): JsonResponse
    {
        $validated = $request->validate([
            'new_primary_device_id' => ['required', 'string', 'max:100'],
            'reason' => ['nullable', 'string', 'max:500'],
        ]);

        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $updated = $this->financeService->handoverPrimaryDevice($request->user(), $trip, $validated, $deviceId);

        return response()->json([
            'data' => (new TripResource($updated))->resolve($request),
            'message' => 'Serah terima HP Utama berhasil dicatat.',
        ]);
    }

    public function listAuditLogs(Request $request): JsonResponse
    {
        $logs = AuditLog::with('actor:id,name,username,role')
            ->orderByDesc('id')
            ->limit((int) $request->query('limit', 100))
            ->get();

        return response()->json(['data' => $logs]);
    }
}
