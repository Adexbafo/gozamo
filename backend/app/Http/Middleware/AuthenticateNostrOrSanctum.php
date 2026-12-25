<?php

namespace App\Http\Middleware;

use App\Contracts\NostrEventVerifierInterface;
use App\Models\User;
use App\Services\SchnorrNostrEventVerifier;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Cache;
use Symfony\Component\HttpFoundation\Response;

/**
 * Authenticates /api/v1 requests via either:
 *  - NIP-98 HTTP Auth (`Authorization: Nostr <base64-encoded kind 27235 event>`), OR
 *  - Sanctum Bearer token (`Authorization: Bearer <token>`).
 */
class AuthenticateNostrOrSanctum
{
    public function __construct(private readonly NostrEventVerifierInterface $verifier) {}

    public function handle(Request $request, Closure $next, ?string $ability = null): Response
    {
        $authHeader = (string) $request->header('Authorization', '');

        if (str_starts_with($authHeader, 'Nostr ')) {
            return $this->handleNip98($request, $next, trim(substr($authHeader, 6)));
        }

        // Delegate Bearer / session auth to Sanctum guard
        $user = Auth::guard('sanctum')->user();
        if ($user === null) {
            return response()->json(['message' => 'Unauthenticated.'], 401);
        }

        if ($ability !== null && method_exists($user, 'currentAccessToken')) {
            $token = $user->currentAccessToken();
            if ($token !== null && ! $user->tokenCan($ability)) {
                return response()->json(['message' => 'Insufficient token scope.'], 403);
            }
        }

        $request->setUserResolver(fn () => $user);
        Auth::setUser($user);

        return $next($request);
    }

    private function handleNip98(Request $request, Closure $next, string $encoded): Response
    {
        if ($encoded === '' || strlen($encoded) > 16384) {
            return response()->json(['message' => 'Invalid NIP-98 authorization header.'], 401);
        }

        $decoded = base64_decode($encoded, true);
        if ($decoded === false) {
            return response()->json(['message' => 'NIP-98 token must be valid base64.'], 401);
        }

        try {
            $event = json_decode($decoded, true, 16, JSON_THROW_ON_ERROR);
        } catch (\JsonException) {
            return response()->json(['message' => 'NIP-98 payload must be valid JSON.'], 401);
        }

        if (! is_array($event)) {
            return response()->json(['message' => 'Invalid NIP-98 event structure.'], 401);
        }

        foreach (['pubkey', 'sig', 'created_at', 'kind', 'tags', 'content'] as $field) {
            if (! array_key_exists($field, $event)) {
                return response()->json(['message' => 'NIP-98 event is missing required fields.'], 401);
            }
        }

        if ((int) $event['kind'] !== 27235 || ! is_int($event['kind'])) {
            return response()->json(['message' => 'NIP-98 event kind must be 27235.'], 401);
        }

        if (! is_int($event['created_at'])) {
            return response()->json(['message' => 'NIP-98 created_at must be a unix timestamp integer.'], 401);
        }

        $window = max(5, (int) config('nostr.nip98_window_seconds', 60));
        if (abs(now()->timestamp - $event['created_at']) > $window) {
            return response()->json(['message' => 'NIP-98 event timestamp is outside the freshness window.'], 401);
        }

        $urlTag = $this->findTagValue($event['tags'], 'u');
        $methodTag = $this->findTagValue($event['tags'], 'method');

        if ($urlTag === null || ! $this->urlMatches($request, $urlTag)) {
            return response()->json(['message' => 'NIP-98 u tag does not match request URL.'], 401);
        }

        if ($methodTag === null || strtoupper($methodTag) !== strtoupper($request->method())) {
            return response()->json(['message' => 'NIP-98 method tag does not match HTTP method.'], 401);
        }

        $payloadTag = $this->findTagValue($event['tags'], 'payload');
        $rawBody = $request->getContent();
        if ($payloadTag !== null) {
            $expectedHash = hash('sha256', $rawBody);
            if (! hash_equals($expectedHash, strtolower($payloadTag))) {
                return response()->json(['message' => 'NIP-98 payload tag hash mismatch.'], 401);
            }
        }

        if (! $this->verifier->verify($event)) {
            return response()->json(['message' => 'Invalid NIP-98 Schnorr signature.'], 401);
        }

        $eventId = SchnorrNostrEventVerifier::computeEventId($event) ?? hash('sha256', $decoded);
        $replayKey = 'nip98:seen:'.$eventId;
        if (! Cache::add($replayKey, true, now()->addSeconds($window * 2))) {
            return response()->json(['message' => 'NIP-98 event replay detected.'], 401);
        }

        $pubkey = strtolower((string) $event['pubkey']);
        $user = User::query()->firstOrCreate(['pubkey' => $pubkey]);

        $request->setUserResolver(fn () => $user);
        $request->attributes->set('auth_method', 'nip98');
        Auth::setUser($user);

        return $next($request);
    }

    private function findTagValue(mixed $tags, string $name): ?string
    {
        if (! is_array($tags)) {
            return null;
        }
        foreach ($tags as $tag) {
            if (is_array($tag) && ($tag[0] ?? null) === $name && isset($tag[1]) && is_string($tag[1])) {
                return $tag[1];
            }
        }

        return null;
    }

    private function urlMatches(Request $request, string $urlTag): bool
    {
        $expected = $request->fullUrl();
        if (hash_equals($expected, $urlTag)) {
            return true;
        }

        // Normalize trailing slash / query sorting edge-case only on exact scheme+host+port+path
        $actualParts = parse_url($expected);
        $tagParts = parse_url($urlTag);
        if (! is_array($actualParts) || ! is_array($tagParts)) {
            return false;
        }

        $actualScheme = strtolower((string) ($actualParts['scheme'] ?? ''));
        $tagScheme = strtolower((string) ($tagParts['scheme'] ?? ''));
        $actualHost = strtolower((string) ($actualParts['host'] ?? ''));
        $tagHost = strtolower((string) ($tagParts['host'] ?? ''));
        $actualPort = $actualParts['port'] ?? ($actualScheme === 'https' ? 443 : 80);
        $tagPort = $tagParts['port'] ?? ($tagScheme === 'https' ? 443 : 80);
        $actualPath = $actualParts['path'] ?? '/';
        $tagPath = $tagParts['path'] ?? '/';
        $actualQuery = $actualParts['query'] ?? '';
        $tagQuery = $tagParts['query'] ?? '';

        return $actualScheme === $tagScheme
            && $actualHost === $tagHost
            && $actualPort === $tagPort
            && $actualPath === $tagPath
            && $actualQuery === $tagQuery;
    }
}
