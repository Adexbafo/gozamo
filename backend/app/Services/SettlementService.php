<?php

namespace App\Services;

use App\Models\Fixture;
use App\Models\Prediction;
use Illuminate\Support\Facades\DB;

class SettlementService
{
    public function settle(Fixture $fixture, string $resultSide): Fixture
    {
        if (! in_array($resultSide, ['home', 'draw', 'away'], true)) {
            throw new \InvalidArgumentException('Invalid fixture result side.');
        }

        return DB::transaction(function () use ($fixture, $resultSide) {
            $fixture = Fixture::query()->lockForUpdate()->findOrFail($fixture->id);
            $fixture->update([
                'result_side' => $resultSide,
                'status' => 'settled',
                'settled_at' => now(),
            ]);

            $predictions = Prediction::query()
                ->where('fixture_id', $fixture->id)
                ->whereIn('payment_status', ['active', 'won', 'lost'])
                ->lockForUpdate()
                ->get();

            $winners = $predictions->where('side', $resultSide);
            $winnerWeight = (float) $winners->sum('effective_weight');
            $netPool = (int) $winners->sum('net_pool_sats');
            $netPool += (int) $predictions->where('side', '!=', $resultSide)->sum('net_pool_sats');

            foreach ($predictions as $prediction) {
                if ($prediction->side !== $resultSide) {
                    $prediction->update([
                        'payment_status' => 'lost',
                        'claim_status' => 'none',
                        'payout_sats' => 0,
                        'settled_at' => now(),
                        'settlement_metadata' => [
                            'outcome' => 'lost',
                            'message' => 'Your prediction did not match the final result.',
                        ],
                    ]);

                    continue;
                }

                $payout = $winnerWeight > 0
                    ? (int) round($netPool * ((float) $prediction->effective_weight / $winnerWeight))
                    : 0;
                $prediction->update([
                    'payment_status' => 'won',
                    'claim_status' => 'pending_claim',
                    'payout_sats' => $payout,
                    'settled_at' => now(),
                    'settlement_metadata' => [
                        'outcome' => 'won',
                        'net_pool_sats' => $netPool,
                        'winner_weight' => $winnerWeight,
                        'effective_weight' => (float) $prediction->effective_weight,
                        'maintenance_fee_bps' => $prediction->fee_bps,
                        'message' => 'Weighted payout calculated after the maintenance fee.',
                    ],
                ]);
            }

            return $fixture->fresh();
        });
    }
}
