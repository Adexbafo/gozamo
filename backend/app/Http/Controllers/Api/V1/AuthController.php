<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\AuthChallenge;
use App\Models\User;
use App\Services\Nip05VerificationService;
use App\Services\NostrAuthService;
use App\Services\SafeWellKnownClient;
use App\Support\SecretRedactor;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    public const TOKEN_ABILITIES = [
        'gozamo:read',
        'gozamo:predict',
        'gozamo:claim',
        'gozamo:clubs',
        'gozamo:profile',
    ];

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
            'id' => ['nullable', 'string', 'size:64', 'regex:/^[a-f0-9]{64}$/i'],
            'pubkey' => ['required', 'string', 'size:64', 'regex:/^[a-f0-9]{64}$/i'],
            'sig' => ['required', 'string', 'size:128', 'regex:/^[a-f0-9]{128}$/i'],
            'created_at' => ['required', 'integer'],
            'kind' => ['required', 'integer'],
            'tags' => ['required', 'array', 'max:32'],
            'content' => ['required', 'string', 'max:2048'],
            'npub' => ['nullable', 'string', 'max:128'],
        ]);

        $user = $authService->verify($event);

        return response()->json([
            'token' => $user->createToken('gozamo-api', self::TOKEN_ABILITIES)->plainTextToken,
            'abilities' => self::TOKEN_ABILITIES,
            'user' => $this->profile($user),
        ]);
    }

    public function me(Request $request)
    {
        return response()->json(['user' => $this->profile($request->user())]);
    }

    public function updateProfile(Request $request, SafeWellKnownClient $urlClient)
    {
        $data = $request->validate([
            'display_name' => ['nullable', 'string', 'max:100'],
            'name' => ['nullable', 'string', 'max:100'],
            'about' => ['nullable', 'string', 'max:500'],
            'avatar_url' => ['nullable', 'string', 'max:2048'],
            'npub' => ['nullable', 'string', 'max:128'],
            'nip05' => ['nullable', 'string', 'max:190'],
            'lud16' => ['nullable', 'string', 'max:190'],
        ]);

        foreach (['display_name', 'name', 'about', 'avatar_url', 'npub', 'nip05', 'lud16'] as $field) {
            if (isset($data[$field]) && SecretRedactor::containsCustodialSecret($data[$field])) {
                throw ValidationException::withMessages([
                    $field => 'Custodial secrets (nsec, NWC URIs, seed phrases) are never accepted or stored by the server.',
                ]);
            }
        }

        if (isset($data['avatar_url']) && trim($data['avatar_url']) !== '') {
            $avatarError = $urlClient->validateHttpsMediaUrl($data['avatar_url']);
            if ($avatarError !== null) {
                throw ValidationException::withMessages([
                    'avatar_url' => 'Invalid avatar URL: '.$avatarError,
                ]);
            }
        }

        if (isset($data['npub']) && $data['npub'] !== '' && ! str_starts_with($data['npub'], 'npub1')) {
            throw ValidationException::withMessages(['npub' => 'The npub must start with npub1.']);
        }

        if (isset($data['nip05']) && $data['nip05'] !== '' && SafeWellKnownClient::parseIdentifier($data['nip05']) === null) {
            throw ValidationException::withMessages(['nip05' => 'NIP-05 must be formatted as name@domain.']);
        }

        if (isset($data['lud16']) && $data['lud16'] !== '' && SafeWellKnownClient::parseIdentifier($data['lud16']) === null) {
            throw ValidationException::withMessages(['lud16' => 'Lightning Address (lud16) must be formatted as name@domain.']);
        }

        /** @var User $user */
        $user = $request->user();
        $updates = [];

        if (array_key_exists('display_name', $data)) {
            $updates['display_name'] = $data['display_name'] !== null ? trim($data['display_name']) : null;
            $updates['name'] = $updates['display_name'];
        } elseif (array_key_exists('name', $data)) {
            $updates['name'] = $data['name'] !== null ? trim($data['name']) : null;
            $updates['display_name'] = $updates['name'];
        }

        if (array_key_exists('about', $data)) {
            $updates['about'] = $data['about'] !== null ? trim($data['about']) : null;
        }

        if (array_key_exists('avatar_url', $data)) {
            $trimmedAvatar = $data['avatar_url'] !== null ? trim($data['avatar_url']) : '';
            $updates['avatar_url'] = $trimmedAvatar !== '' ? $trimmedAvatar : null;
        }

        if (array_key_exists('npub', $data)) {
            $updates['npub'] = $data['npub'] ?: null;
        }
        if (array_key_exists('lud16', $data)) {
            $updates['lud16'] = $data['lud16'] ? strtolower(trim($data['lud16'])) : null;
        }
        if (array_key_exists('nip05', $data)) {
            $nextNip05 = $data['nip05'] ? strtolower(trim($data['nip05'])) : null;
            if ($nextNip05 !== $user->nip05) {
                $updates['nip05'] = $nextNip05;
                $updates['nip05_status'] = 'unverified';
                $updates['nip05_verified_at'] = null;
            }
        }

        if ($updates !== []) {
            $user->forceFill($updates)->save();
        }

        return response()->json(['user' => $this->profile($user->fresh())]);
    }

    public function verifyNip05(Request $request, Nip05VerificationService $verifier)
    {
        /** @var User $user */
        $user = $request->user();

        $data = $request->validate([
            'nip05' => ['nullable', 'string', 'max:190'],
        ]);

        $target = isset($data['nip05']) && trim($data['nip05']) !== ''
            ? strtolower(trim($data['nip05']))
            : (string) ($user->nip05 ?? '');

        if ($target === '') {
            throw ValidationException::withMessages(['nip05' => 'Provide a NIP-05 identifier (name@domain) to verify.']);
        }

        if (SecretRedactor::containsCustodialSecret($target)) {
            throw ValidationException::withMessages([
                'nip05' => 'Custodial secrets (nsec, NWC URIs, seed phrases) are never accepted or stored by the server.',
            ]);
        }

        $result = $verifier->verify($target, (string) $user->pubkey);

        $user->forceFill([
            'nip05' => $result['nip05'],
            'nip05_status' => $result['status'],
            'nip05_verified_at' => $result['verified'] ? now() : null,
        ])->save();

        return response()->json([
            'verified' => $result['verified'],
            'status' => $result['status'],
            'nip05' => $result['nip05'],
            'error' => $result['error'] ?? null,
            'user' => $this->profile($user->fresh()),
        ], $result['verified'] ? 200 : 422);
    }

    private function profile(User $user): array
    {
        $predictions = $user->predictions()->get();

        return [
            'pubkey' => $user->pubkey,
            'npub' => $user->npub,
            'display_name' => $user->display_name ?? $user->name,
            'name' => $user->name ?? $user->display_name,
            'about' => $user->about,
            'avatar_url' => $user->avatar_url,
            'nip05' => $user->nip05,
            'nip05_status' => $user->nip05_status ?? 'unverified',
            'nip05_verified_at' => $user->nip05_verified_at?->toIso8601String(),
            'lud16' => $user->lud16,
            'stats' => [
                'predictions' => $predictions->count(),
                'active' => $predictions->where('payment_status', 'active')->count(),
                'won' => $predictions->where('payment_status', 'won')->count(),
                'lost' => $predictions->where('payment_status', 'lost')->count(),
                'claimable_sats' => (int) $predictions->where('claim_status', 'pending_claim')->sum('payout_sats'),
            ],
        ];
    }
}
