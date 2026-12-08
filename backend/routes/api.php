<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\FinanceController;
use App\Http\Controllers\Api\V1\MasterController;
use App\Http\Controllers\Api\V1\OcrController;
use App\Http\Controllers\Api\V1\PosController;
use App\Http\Controllers\Api\V1\StoreController;
use App\Http\Controllers\Api\V1\SyncController;
use App\Http\Controllers\Api\V1\TripController;
use App\Http\Controllers\Api\V1\WarehousePurchaseController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::get('/health', fn () => response()->json([
        'data' => ['status' => 'ok', 'app' => 'CV Madi Jaya Ops API', 'time' => now()->toIso8601String()],
        'message' => 'Server operasional siap.',
    ]));

    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');

    Route::middleware('auth:sanctum')->group(function () {
        Route::get('/auth/me', [AuthController::class, 'me']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);

        // Bootstrap & Master Read (RBAC Resource strips modal/HPP for Kru)
        Route::get('/master/bootstrap', [MasterController::class, 'bootstrap']);
        Route::get('/warehouses', [MasterController::class, 'listWarehouses']);
        Route::get('/products', [MasterController::class, 'listProducts']);
        Route::get('/bs-categories', [MasterController::class, 'listBsCategories']);
        Route::get('/vehicles', [MasterController::class, 'listVehicles']);

        // Stores (Bos & Kru read/create/update; special price write is Bos only)
        Route::get('/stores', [StoreController::class, 'index']);
        Route::post('/stores', [StoreController::class, 'store'])->middleware('idempotent');
        Route::put('/stores/{store}', [StoreController::class, 'update']);
        Route::get('/stores/{store}/condition', [StoreController::class, 'condition']);
        Route::get('/stores/{store}/special-prices', [StoreController::class, 'specialPrices']);

        // Trip & Stock Reads + Crew Operational Writes
        Route::get('/trips/current', [TripController::class, 'current']);
        Route::get('/trips/{trip}/stock', [TripController::class, 'fleetStock']);
        Route::get('/trips/{trip}/summary', [FinanceController::class, 'tripSummary']);

        Route::post('/stock/transfer', [TripController::class, 'transfer'])->middleware(['idempotent', 'primary.writer']);
        Route::post('/stock/transit-damage', [TripController::class, 'transitDamage'])->middleware(['idempotent', 'primary.writer']);

        // POS, BS Returns, Receivables & Revisions
        Route::post('/visits', [PosController::class, 'createVisit'])->middleware(['idempotent', 'primary.writer']);
        Route::post('/pos/checkout', [PosController::class, 'checkout'])->middleware(['idempotent', 'primary.writer']);
        Route::post('/pos/bs-return-only', [PosController::class, 'standaloneBsReturn'])->middleware(['idempotent', 'primary.writer']);

        Route::get('/invoices', [PosController::class, 'indexInvoices']);
        Route::post('/invoices/{invoice}/revise', [PosController::class, 'revise'])->middleware(['idempotent', 'primary.writer']);
        Route::post('/invoices/{invoice}/printed', [PosController::class, 'markPrinted']);

        Route::get('/receivables', [PosController::class, 'receivables']);
        Route::post('/payments/pay-receivable', [PosController::class, 'payReceivable'])->middleware(['idempotent', 'primary.writer']);

        // Expenses & Batch Offline Sync
        Route::get('/expenses', [FinanceController::class, 'listExpenses']);
        Route::post('/expenses', [FinanceController::class, 'storeExpense'])->middleware(['idempotent', 'primary.writer']);
        Route::post('/sync/push', [SyncController::class, 'push']);

        // BOS-ONLY ENDPOINTS
        Route::middleware('role:bos')->group(function () {
            Route::post('/warehouses', [MasterController::class, 'storeWarehouse']);
            Route::put('/warehouses/{warehouse}', [MasterController::class, 'updateWarehouse']);
            Route::post('/products', [MasterController::class, 'storeProduct']);
            Route::put('/products/{product}', [MasterController::class, 'updateProduct']);
            Route::post('/products/upload-photo', [MasterController::class, 'uploadProductPhoto']);
            Route::post('/bs-categories', [MasterController::class, 'storeBsCategory']);
            Route::put('/bs-categories/{bsCategory}', [MasterController::class, 'updateBsCategory']);
            Route::post('/vehicles', [MasterController::class, 'storeVehicle']);
            Route::put('/vehicles/{vehicle}', [MasterController::class, 'updateVehicle']);

            Route::post('/stores/{store}/special-prices', [StoreController::class, 'upsertSpecialPrice']);
            Route::put('/stores/{store}/special-prices', [StoreController::class, 'upsertSpecialPrice']);
            Route::delete('/stores/{store}/special-prices/{productId}', [StoreController::class, 'deleteSpecialPrice']);

            Route::post('/trips', [TripController::class, 'store'])->middleware('idempotent');
            Route::put('/trips/{trip}/priorities', [TripController::class, 'updatePriorities']);
            Route::post('/trips/{trip}/activate', [TripController::class, 'activate']);
            Route::post('/trips/{trip}/close', [FinanceController::class, 'closeTrip'])->middleware('idempotent');
            Route::post('/trips/{trip}/handover-device', [FinanceController::class, 'handoverDevice']);

            Route::get('/warehouses/{warehouse}/obligations', [WarehousePurchaseController::class, 'checkObligations']);
            Route::get('/warehouse-purchases', [WarehousePurchaseController::class, 'index']);
            Route::post('/warehouse-purchases', [WarehousePurchaseController::class, 'store'])->middleware(['idempotent', 'primary.writer']);

            Route::post('/ocr/upload-photo', [OcrController::class, 'uploadPhoto']);
            Route::post('/ocr/drafts', [OcrController::class, 'storeDraft'])->middleware('idempotent');
            Route::post('/ocr/finalize', [OcrController::class, 'finalize'])->middleware(['idempotent', 'primary.writer']);
            Route::get('/ocr/aliases/{warehouse}', [OcrController::class, 'listAliases']);
            Route::post('/ocr/aliases/{warehouse}', [OcrController::class, 'storeAlias']);
            Route::delete('/ocr/aliases/{alias}', [OcrController::class, 'deleteAlias']);

            Route::get('/bank-transfers', [FinanceController::class, 'listBankTransfers']);
            Route::post('/bank-transfers/{payment}/validate', [FinanceController::class, 'validateTransfer']);
            Route::get('/audit-logs', [FinanceController::class, 'listAuditLogs']);
        });
    });
});
