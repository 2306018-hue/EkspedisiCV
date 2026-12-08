<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\SyncPushRequest;
use App\Services\SyncService;
use Illuminate\Http\JsonResponse;

class SyncController extends Controller
{
    public function __construct(
        private readonly SyncService $syncService,
    ) {}

    public function push(SyncPushRequest $request): JsonResponse
    {
        $deviceId = (string) $request->header('X-Device-Id', 'unknown');
        $results = $this->syncService->pushBatch(
            $request->user(),
            $request->validated('operations'),
            $deviceId
        );

        $syncedCount = count(array_filter($results, fn ($r) => ($r['status'] ?? '') === 'synced'));
        $failedCount = count($results) - $syncedCount;

        return response()->json([
            'data' => [
                'synced_count' => $syncedCount,
                'failed_count' => $failedCount,
                'results' => $results,
            ],
            'message' => $failedCount === 0
                ? "{$syncedCount} antrean berhasil disinkronkan ke server."
                : "{$syncedCount} berhasil, {$failedCount} gagal disinkronkan.",
        ]);
    }
}
