<?php

namespace App\Http\Controllers\Api\V1;

use App\Contracts\PaymentGatewayInterface;
use App\Http\Controllers\Controller;
use App\Models\Prediction;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ClaimController extends Controller
{
    public function index(Request $request)
    {
        $claims = Prediction::query()
            ->where(function ($query) use ($request) {
                $query->where('user_id', $request->user()->id)
                    ->where(function ($query) {
                        $query->whereIn('claim_status', ['pending_claim', 'processing', 'claimed'])
                            ->orWhere('payment_status', 'lost');
                    });
            })
            ->with('fixture')
            ->latest()
            ->get();

        return response()->json(['claims' => $claims]);
    }

    public function withdraw(Request $request, Prediction $prediction, PaymentGatewayInterface $gateway)
    {
        $data = $request->validate([
            'rail' => ['required', 'in:sats,xmr'],
            'destination' => ['required', 'string', 'max:255'],
        ]);
        abort_unless($prediction->user_id === $request->user()->id, 404);

        if ($data['rail'] === 'sats' && preg_match('/^ln(bc|tb)[0-9a-z]+$/i', $data['destination']) !== 1) {
            throw ValidationException::withMessages(['destination' => 'A valid mock BOLT11 Lightning invoice is required.']);
        }
        if ($data['rail'] === 'xmr' && preg_match('/^[48][0-9A-Za-z]{94,}$/', $data['destination']) !== 1) {
            throw ValidationException::withMessages(['destination' => 'A valid Monero subaddress is required.']);
        }

        $receipt = DB::transaction(function () use ($prediction, $data, $gateway) {
            $prediction = Prediction::query()->lockForUpdate()->findOrFail($prediction->id);
            if ($prediction->payment_status !== 'won') {
                throw ValidationException::withMessages(['prediction' => 'This prediction has no claimable payout.']);
            }
            if ($prediction->claim_status === 'processing' || $prediction->claim_status === 'claimed') {
                throw ValidationException::withMessages(['prediction' => 'This payout has already been claimed or is processing.']);
            }
            if ($prediction->claim_status !== 'pending_claim') {
                throw ValidationException::withMessages(['prediction' => 'This prediction is not ready for withdrawal.']);
            }

            $prediction->update([
                'claim_status' => 'processing',
                'payout_destination' => $data['destination'],
            ]);
            $payout = $gateway->executePayout(
                $data['rail'],
                $prediction->id,
                $prediction->payout_sats,
                $data['destination'],
            );
            $prediction->update([
                'claim_status' => 'claimed',
                'payout_reference' => $payout['reference'],
                'claimed_at' => now(),
            ]);

            return $payout;
        });

        return response()->json([
            'prediction_id' => $prediction->id,
            'claim_status' => 'claimed',
            'payout' => $receipt,
        ]);
    }
}
