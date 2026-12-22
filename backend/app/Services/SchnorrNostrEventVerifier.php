<?php

namespace App\Services;

use App\Contracts\NostrEventVerifierInterface;

class SchnorrNostrEventVerifier implements NostrEventVerifierInterface
{
    public function verify(array $event): bool
    {
        throw new \LogicException('Real NIP-98 BIP-340 Schnorr verification is not configured.');
    }
}
