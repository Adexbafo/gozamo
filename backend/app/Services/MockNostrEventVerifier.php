<?php

namespace App\Services;

use App\Contracts\NostrEventVerifierInterface;

class MockNostrEventVerifier implements NostrEventVerifierInterface
{
    public function verify(array $event): bool
    {
        return isset($event['pubkey'], $event['sig'])
            && preg_match('/^[a-f0-9]{64}$/i', (string) $event['pubkey']) === 1
            && preg_match('/^[a-f0-9]{128}$/i', (string) $event['sig']) === 1;
    }

    /**
     * Create a new class instance.
     */
    public function __construct()
    {
        //
    }
}
