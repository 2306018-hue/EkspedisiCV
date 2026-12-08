<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\LoginRequest;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    public function login(LoginRequest $request): JsonResponse
    {
        $validated = $request->validated();
        $user = User::where('username', $validated['username'])->first();

        if (! $user || ! Hash::check($validated['password'], $user->password)) {
            return response()->json([
                'message' => 'Nama pengguna atau kata sandi salah.',
                'code' => 'INVALID_CREDENTIALS',
            ], 401);
        }

        if (! $user->is_active) {
            return response()->json([
                'message' => 'Akun ini sedang dinonaktifkan oleh manajemen.',
                'code' => 'INACTIVE_ACCOUNT',
            ], 403);
        }

        $deviceName = trim((string) ($validated['device_id'] ?? $request->header('X-Device-Id', 'mobile-client')));
        $token = $user->createToken($deviceName !== '' ? $deviceName : 'mobile-client')->plainTextToken;

        return response()->json([
            'data' => [
                'token' => $token,
                'user' => [
                    'id' => $user->id,
                    'name' => $user->name,
                    'username' => $user->username,
                    'role' => $user->role,
                    'is_active' => (bool) $user->is_active,
                ],
            ],
            'message' => 'Berhasil masuk sebagai '.($user->isBos() ? 'Bos (Manajer)' : 'Kru Lapangan').'.',
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user();

        return response()->json([
            'data' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'role' => $user->role,
                'is_active' => (bool) $user->is_active,
            ],
            'message' => 'Data pengguna aktif.',
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json([
            'data' => null,
            'message' => 'Berhasil keluar dari sistem.',
        ]);
    }
}
