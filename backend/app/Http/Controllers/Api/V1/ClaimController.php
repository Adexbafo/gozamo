<?php

namespace App\Http\Controllers\Api\V1;

use App\Contracts\PaymentGatewayInterface;
use App\Http\Controllers\Controller;
use App\Models\Prediction;
use App\Models\User;
use App\Services\IdempotencyService;
use App\Services\PayoutRoutingService;
use App\Services\SafeWellKnownClient;
use App\Support\SecretRedactor;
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

    /**
     * Resolves the user's payout destination preview using deterministic fallback:
     *  1. Explicit lud16 Lightning Address (validated via /.well-known/lnurlp/<name>)
     *  2. NIP-05 LNURL-pay probe (/.well-known/lnurlp/<name>)
     *  3. Manual fallback (lud16, BOLT11 invoice, or optional Monero subaddress)
     */
    public function payoutRoute(Request $request, PayoutRoutingService $routing)
    {
        $data = $request->validate([
            'lud16' => ['nullable', 'string', 'max:190'],
            'nip05' => ['nullable', 'string', 'max:190'],
        ]);

        foreach (['lud16', 'nip05'] as $field) {
            if (isset($data[$field]) && SecretRedactor::containsCustodialSecret($data[$field])) {
                throw ValidationException::withMessages([
                    $field => 'Custodial secrets (nsec, NWC URIs, seed phrases) are never accepted.',
                ]);
            }
        }

        /** @var User $user */
        $user = $request->user();
        $lud16 = array_key_exists('lud16', $data) ? $data['lud16'] : $user->lud16;
        $nip05 = array_key_exists('nip05', $data) ? $data['nip05'] : $user->nip05;

        return response()->json([
            'payout_route' => $routing->resolve($lud16, $nip05),
        ]);
    }

    public function withdraw(
        Request $request,
        Prediction $prediction,
        PaymentGatewayInterface $gateway,
        PayoutRoutingService $routing,
        IdempotencyService $idempotency,
    ) {
        $routeKey = "claims.{$prediction->id}.withdraw";
        if ($replayed = $idempotency->check($request, $routeKey)) {
            return $replayed;
        }

        $data = $request->validate([
            'rail' => ['required', 'in:sats,xmr,lud16'],
            'destination' => ['required', 'string', 'min:4', 'max:1024'],
        ]);

        abort_unless($prediction->user_id === $request->user()->id, 404);

        $destination = trim($data['destination']);
        if (SecretRedactor::containsCustodialSecret($destination)) {
            throw ValidationException::withMessages([
                'destination' => 'Never submit NWC URIs, nsec keys, or seed phrases as a payout destination.',
            ]);
        }

        $effectiveRail = $data['rail'];

        if ($data['rail'] === 'sats') {
            $isBolt11 = preg_match('/^ln(bc|tb)[0-9a-z]+$/i', $destination) === 1;
            $isLud16 = SafeWellKnownClient::parseIdentifier($destination) !== null;
            if (! $isBolt11 && ! $isLud16) {
                throw ValidationException::withMessages([
                    'destination' => 'A valid BOLT11 Lightning invoice or Lightning Address (lud16) is required.',
                ]);
            }
            if ($isLud16) {
                $effectiveRail = 'lud16';
            }
        }

        if ($effectiveRail === 'lud16') {
            if (SafeWellKnownClient::parseIdentifier($destination) === null) {
                throw ValidationException::withMessages([
                    'destination' => 'A valid Lightning Address (name@domain) is required.',
                ]);
            }
            $probe = $routing->probeLnurlPay($destination);
            if (! $probe['ok']) {
                throw ValidationException::withMessages([
                    'destination' => 'Lightning Address LNURL-pay validation failed: '.($probe['error'] ?? 'unreachable'),
                ]);
            }
        }

        if ($data['rail'] === 'xmr' && preg_match('/^[48][1-9A-HJ-NP-Za-km-z]{94}$/', $destination) !== 1) {
            throw ValidationException::withMessages([
                'destination' => 'A valid 95-character base58 Monero primary or subaddress is required.',
            ]);
        }

        $receipt = DB::transaction(function () use ($prediction, $effectiveRail, $destination, $gateway) {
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
                'payout_destination' => $destination,
            ]);
            $payout = $gateway->executePayout(
                $effectiveRail,
                $prediction->id,
                $prediction->payout_sats,
                $destination,
            );
            $prediction->update([
                'claim_status' => 'claimed',
                'payout_reference' => $payout['reference'],
                'claimed_at' => now(),
            ]);

            return $payout;
        });

        $payload = [
            'prediction_id' => $prediction->id,
            'claim_status' => 'claimed',
            'payout' => $receipt,
        ];
        $idempotency->store($request, $routeKey, $payload, 200);

        return response()->json($payload);
    }
}
