<?php

namespace App\Services;

use App\Contracts\NostrEventVerifierInterface;

/**
 * Test/local-only stub verifier. Must NEVER be bound in production.
 */
class MockNostrEventVerifier implements NostrEventVerifierInterface
{
    public function verify(array $event): bool
    {
        if (! app()->environment(['local', 'testing']) || config('nostr.mock_verification', false) !== true) {
            return false;
        }

        return isset($event['pubkey'], $event['sig'])
            && preg_match('/^[a-f0-9]{64}$/i', (string) $event['pubkey']) === 1
            && preg_match('/^[a-f0-9]{128}$/i', (string) $event['sig']) === 1;
    }
}
