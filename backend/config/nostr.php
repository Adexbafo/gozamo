<?php

return [
    /*
     | Mock Nostr signature verification is strictly disabled by default and
     | can only activate when APP_ENV is local or testing.
     */
    'mock_verification' => (bool) env('NOSTR_MOCK_VERIFICATION', false),

    /*
     | NIP-98 HTTP Auth freshness window in seconds (event created_at drift).
     */
    'nip98_window_seconds' => (int) env('NOSTR_NIP98_WINDOW_SECONDS', 60),

    /*
     | Shared cache store name for NIP-98 & webhook replay protection across workers.
     | Null uses the app default cache store (configured as database/redis, not process memory).
     */
    'replay_cache_store' => env('NOSTR_REPLAY_CACHE_STORE'),

    /*
     | Challenge auth window for POST /api/v1/auth/verify.
     */
    'auth_event_window_seconds' => (int) env('NOSTR_AUTH_EVENT_WINDOW_SECONDS', 300),

    /*
     | HMAC-SHA256 secret and max clock-skew window (seconds) for payment webhooks.
     */
    'payment_webhook_secret' => env('PAYMENT_WEBHOOK_SECRET'),
    'webhook_max_skew_seconds' => (int) env('PAYMENT_WEBHOOK_MAX_SKEW_SECONDS', 300),

    /*
     | Safe outbound /.well-known/ and NIP-11 relay metadata fetch limits (SSRF hardening).
     */
    'well_known_timeout_seconds' => (int) env('WELL_KNOWN_TIMEOUT_SECONDS', 4),
    'well_known_connect_timeout_seconds' => (int) env('WELL_KNOWN_CONNECT_TIMEOUT_SECONDS', 2),
    'well_known_max_bytes' => (int) env('WELL_KNOWN_MAX_BYTES', 65536),
];
