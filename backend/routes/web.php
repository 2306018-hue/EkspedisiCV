<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return response()->json([
        'data' => [
            'app' => 'CV Madi Jaya Ops API',
            'version' => 'v1',
            'health' => '/api/v1/health',
        ],
        'message' => 'Layanan API distribusi CV Madi Jaya aktif.',
    ]);
});
