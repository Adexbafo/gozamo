<?php

namespace App\Contracts;

interface NostrEventVerifierInterface
{
    public function verify(array $event): bool;
}
