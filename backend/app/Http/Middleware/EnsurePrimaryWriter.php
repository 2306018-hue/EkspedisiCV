<?php

namespace App\Http\Middleware;

use App\Models\Invoice;
use App\Models\Trip;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsurePrimaryWriter
{
    public function handle(Request $request, Closure $next): Response
    {
        $deviceId = trim((string) $request->header('X-Device-Id', ''));
        $trip = $this->resolveTargetTrip($request);

        if ($trip && $trip->status === 'active' && ! empty($trip->primary_device_id)) {
            if ($deviceId === '' || $deviceId !== $trip->primary_device_id) {
                return response()->json([
                    'message' => 'Perangkat ini dalam Mode Lihat. Pencatatan transaksi aktif hanya diizinkan dari HP Utama.',
                    'code' => 'PRIMARY_WRITER_CONFLICT',
                    'errors' => [
                        'device_id' => [
                            'Perangkat aktif tidak sesuai dengan HP Utama perjalanan ('.$trip->primary_device_id.').',
                        ],
                    ],
                ], 409);
            }
        }

        return $next($request);
    }

    private function resolveTargetTrip(Request $request): ?Trip
    {
        $tripClientUuid = $request->input('trip_client_uuid');
        if (is_string($tripClientUuid) && $tripClientUuid !== '') {
            $byUuid = Trip::where('client_uuid', $tripClientUuid)->first();
            if ($byUuid) {
                return $byUuid;
            }
        }

        $tripParam = $request->route('trip') ?? $request->input('trip_id');
        if ($tripParam instanceof Trip) {
            return $tripParam;
        }
        if (is_numeric($tripParam)) {
            return Trip::find((int) $tripParam);
        }

        $invoiceClientUuid = $request->input('invoice_client_uuid');
        if (is_string($invoiceClientUuid) && $invoiceClientUuid !== '') {
            $inv = Invoice::where('client_uuid', $invoiceClientUuid)->first();
            if ($inv) {
                return Trip::find($inv->trip_id);
            }
        }

        $invoiceParam = $request->route('invoice') ?? $request->input('invoice_id');
        if ($invoiceParam instanceof Invoice) {
            return Trip::find($invoiceParam->trip_id);
        }
        if (is_numeric($invoiceParam)) {
            $inv = Invoice::find((int) $invoiceParam);
            if ($inv) {
                return Trip::find($inv->trip_id);
            }
        }

        return Trip::where('status', 'active')->latest('id')->first();
    }
}
