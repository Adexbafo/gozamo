<?php

namespace App\Contracts;

interface PaymentGatewayInterface
{
    public function createBolt11Invoice(int $predictionId, int $sats): string;

    public function createMoneroSubaddress(int $predictionId): string;

    public function executePayout(string $rail, int $predictionId, int $sats, string $destination): array;
}
