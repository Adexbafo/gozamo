<?php

namespace App\Services;

use App\Models\IdempotencyKey;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Provides replay-safe Idempotency-Key handling for state-mutating endpoints
 * (predictions and claim withdrawals), scoped to (user_id, route, key).
 */
class IdempotencyService
{
    public const HEADER = 'Idempotency-Key';

    /**
     * Checks whether a matching idempotency key already exists.
     * Returns a replayed JsonResponse, a 409 conflict JsonResponse, or null to proceed.
     */
    public function check(Request $request, string $route): ?JsonResponse
    {
        $key = $this->extractKey($request);
        if ($key === null) {
            return null;
        }

        $userId = $request->user()?->id;
        if ($userId === null) {
            return null;
        }

        $existing = IdempotencyKey::query()
            ->where('user_id', $userId)
            ->where('route', $route)
            ->where('idempotency_key', $key)
            ->where('expires_at', '>', now())
            ->first();

        if ($existing === null) {
            return null;
        }

        $requestHash = $this->requestHash($request);
        if (! hash_equals($existing->request_hash, $requestHash)) {
            return response()->json([
                'message' => 'Idempotency-Key was already used with a different request payload.',
            ], 409);
        }

        $response = response()->json($existing->response_body, $existing->status_code);
        $response->headers->set('Idempotency-Replayed', 'true');

        return $response;
    }

    /**
     * Persists the JSON response payload for future retries of the same key.
     *
     * @param  array<string, mixed>  $body
     */
    public function store(Request $request, string $route, array $body, int $statusCode = 200): void
    {
        $key = $this->extractKey($request);
        $userId = $request->user()?->id;
        if ($key === null || $userId === null) {
            return;
        }

        IdempotencyKey::query()->updateOrCreate(
            [
                'user_id' => $userId,
                'route' => $route,
                'idempotency_key' => $key,
            ],
            [
                'request_hash' => $this->requestHash($request),
                'status_code' => $statusCode,
                'response_body' => $body,
                'expires_at' => now()->addHours(24),
            ],
        );
    }

    public function extractKey(Request $request): ?string
    {
        $raw = trim((string) $request->header(self::HEADER, ''));
        if ($raw === '') {
            return null;
        }
        if (preg_match('/^[A-Za-z0-9._:-]{8,128}$/', $raw) !== 1) {
            return null;
        }

        return $raw;
    }

    private function requestHash(Request $request): string
    {
        return hash('sha256', strtoupper($request->method()).'|'.$request->path().'|'.$request->getContent());
    }
}
