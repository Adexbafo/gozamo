<?php

namespace App\Http\Controllers\Api\V1;

use App\Contracts\PaymentGatewayInterface;
use App\Http\Controllers\Controller;
use App\Models\Fixture;
use App\Models\Prediction;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class PredictionController extends Controller
{
    public function store(Request $request, Fixture $fixture, PaymentGatewayInterface $gateway)
    {
        $data = $request->validate([
            'side' => ['required', 'in:home,draw,away'],
            'rail' => ['required', 'in:sats,xmr'],
            'stake_sats' => ['required', 'integer', 'min:1'],
        ]);
        if ($data['stake_sats'] < $fixture->min_sats || $data['stake_sats'] > $fixture->max_sats) {
            throw ValidationException::withMessages([
                'stake_sats' => "Stake must be between {$fixture->min_sats} and {$fixture->max_sats} sats.",
            ]);
        }

        $prediction = DB::transaction(function () use ($fixture, $request, $data, $gateway) {
            $fixture = Fixture::query()->lockForUpdate()->findOrFail($fixture->id);
            $feeSats = (int) round($data['stake_sats'] * $fixture->fee_bps / 10000);
            $netPoolSats = $data['stake_sats'] - $feeSats;
            $matchWeight = (float) $fixture->base_weight;
            $earlyBonusPct = (int) $fixture->early_bonus_pct;
            $effectiveWeight = round($matchWeight * (1 + $earlyBonusPct / 100), 4);

            $prediction = Prediction::create([
                'user_id' => $request->user()->id,
                'fixture_id' => $fixture->id,
                'side' => $data['side'],
                'rail' => $data['rail'],
                'stake_sats' => $data['stake_sats'],
                'fee_bps' => $fixture->fee_bps,
                'fee_sats' => $feeSats,
                'net_pool_sats' => $netPoolSats,
                'match_weight' => $matchWeight,
                'early_bonus_pct' => $earlyBonusPct,
                'effective_weight' => $effectiveWeight,
                'payment_status' => 'pending_payment',
                'claim_status' => 'none',
                'payment_request' => null,
            ]);

            $prediction->update([
                'payment_request' => $data['rail'] === 'sats'
                    ? $gateway->createBolt11Invoice($prediction->id, $data['stake_sats'])
                    : $gateway->createMoneroSubaddress($prediction->id),
            ]);
            $fixture->increment('pool_sats', $netPoolSats);
            if ($data['rail'] === 'xmr') {
                $fixture->increment('pool_xmr', $data['stake_sats'] / 2900000);
            }

            return $prediction;
        });

        return response()->json([
            'prediction_id' => $prediction->id,
            'payment_rail' => $prediction->rail,
            'payment_request' => $prediction->payment_request,
            'expires_at' => now()->addMinutes(30)->toIso8601String(),
            'breakdown' => [
                'stake_sats' => $prediction->stake_sats,
                'fee_bps' => $prediction->fee_bps,
                'fee_sats' => $prediction->fee_sats,
                'net_pool_sats' => $prediction->net_pool_sats,
                'match_weight' => (float) $prediction->match_weight,
                'early_bonus_pct' => $prediction->early_bonus_pct,
                'effective_weight' => (float) $prediction->effective_weight,
            ],
        ], 201);
    }

    public function show(Request $request, Prediction $prediction)
    {
        abort_unless($prediction->user_id === $request->user()->id, 404);

        return response()->json(['prediction' => $prediction->load('fixture')]);
    }

    public function webhook(Request $request)
    {
        $data = $request->validate([
            'prediction_id' => ['required', 'integer', 'exists:predictions,id'],
        ]);
        $prediction = DB::transaction(function () use ($data) {
            $prediction = Prediction::query()->lockForUpdate()->findOrFail($data['prediction_id']);
            if ($prediction->payment_status === 'pending_payment') {
                $prediction->update([
                    'payment_status' => 'active',
                    'paid_at' => now(),
                ]);
            }

            return $prediction;
        });

        return response()->json(['prediction' => $prediction]);
    }
}
