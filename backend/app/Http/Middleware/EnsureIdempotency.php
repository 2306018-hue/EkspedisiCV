<?php

namespace App\Http\Middleware;

use App\Models\IdempotencyKey;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureIdempotency
{
    public function handle(Request $request, Closure $next): Response
    {
        $key = trim((string) ($request->header('Idempotency-Key') ?: $request->input('client_uuid', '')));
        if ($key === '' || strlen($key) > 36) {
            return $next($request);
        }

        $existing = IdempotencyKey::find($key);
        if ($existing) {
            $body = is_array($existing->response_body_json)
                ? $existing->response_body_json
                : [];
            $body['idempotent_replay'] = true;

            return response()->json($body, $existing->response_code);
        }

        $response = $next($request);
        $status = $response->getStatusCode();

        if ($status >= 200 && $status < 300) {
            $decoded = json_decode((string) $response->getContent(), true);
            IdempotencyKey::firstOrCreate(
                ['client_uuid' => $key],
                [
                    'user_id' => $request->user()?->id,
                    'device_id' => $request->header('X-Device-Id'),
                    'endpoint' => '/'.ltrim($request->path(), '/'),
                    'http_method' => $request->method(),
                    'response_code' => $status,
                    'response_body_json' => is_array($decoded) ? $decoded : ['raw' => $response->getContent()],
                    'created_at' => now(),
                ]
            );
        }

        return $response;
    }
}
