<?php

namespace App\Services;

use App\Contracts\PaymentGatewayInterface;
use Illuminate\Support\Str;

class MockPaymentGateway implements PaymentGatewayInterface
{
    public function createBolt11Invoice(int $predictionId, int $sats): string
    {
        return 'lnbc'.($sats * 1000).'n1mock'.substr(hash('sha256', 'bolt-'.$predictionId), 0, 32);
    }

    public function createMoneroSubaddress(int $predictionId): string
    {
        return '4'.Str::upper(substr(hash('sha256', 'xmr-'.$predictionId), 0, 95));
    }

    public function executePayout(string $rail, int $predictionId, int $sats, string $destination): array
    {
        return [
            'reference' => 'mock-'.Str::lower($rail).'-'.substr(hash('sha256', $predictionId.'-'.$destination.'-'.now()->timestamp), 0, 20),
            'sats' => $sats,
            'destination' => $destination,
        ];
    }
}
