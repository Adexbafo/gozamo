<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\AuthChallenge;
use App\Services\NostrAuthService;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class AuthController extends Controller
{
    public function challenge()
    {
        $challenge = AuthChallenge::create([
            'nonce' => Str::random(32),
            'expires_at' => now()->addMinutes(5),
        ]);

        return response()->json([
            'nonce' => $challenge->nonce,
            'expires_at' => $challenge->expires_at->toIso8601String(),
        ]);
    }

    public function verify(Request $request, NostrAuthService $authService)
    {
        $event = $request->validate([
            'pubkey' => ['required', 'string'],
            'sig' => ['required', 'string'],
            'created_at' => ['required', 'integer'],
            'kind' => ['required', 'integer'],
            'tags' => ['required', 'array'],
            'content' => ['required', 'string'],
            'npub' => ['nullable', 'string'],
        ]);
        $user = $authService->verify($event);

        return response()->json([
            'token' => $user->createToken('gozamo-api')->plainTextToken,
            'user' => $this->profile($user),
        ]);
    }

    public function me(Request $request)
    {
        return response()->json(['user' => $this->profile($request->user())]);
    }

    private function profile($user): array
    {
        $predictions = $user->predictions()->get();

        return [
            'pubkey' => $user->pubkey,
            'npub' => $user->npub,
            'stats' => [
                'predictions' => $predictions->count(),
                'active' => $predictions->where('payment_status', 'active')->count(),
                'won' => $predictions->where('payment_status', 'won')->count(),
                'lost' => $predictions->where('payment_status', 'lost')->count(),
                'claimable_sats' => $predictions->where('claim_status', 'pending_claim')->sum('payout_sats'),
            ],
        ];
    }
}
