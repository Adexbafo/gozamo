<?php

namespace App\Services;

use App\Contracts\NostrEventVerifierInterface;
use App\Models\AuthChallenge;
use App\Models\User;
use App\Support\SecretRedactor;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class NostrAuthService
{
    public function __construct(private readonly NostrEventVerifierInterface $verifier) {}

    public function verify(array $event): User
    {
        foreach (['pubkey', 'sig', 'created_at', 'kind', 'tags', 'content'] as $field) {
            if (! array_key_exists($field, $event)) {
                throw ValidationException::withMessages(['event' => 'The signed Nostr event is incomplete.']);
            }
        }

        $pubkey = (string) $event['pubkey'];
        if (preg_match('/^[a-f0-9]{64}$/i', $pubkey) !== 1) {
            throw ValidationException::withMessages(['pubkey' => 'The pubkey must be 64 hexadecimal characters.']);
        }

        $sig = (string) $event['sig'];
        if (preg_match('/^[a-f0-9]{128}$/i', $sig) !== 1) {
            throw ValidationException::withMessages(['sig' => 'The signature must be 128 hexadecimal characters.']);
        }

        if (! is_int($event['kind']) || $event['kind'] !== 27235) {
            throw ValidationException::withMessages(['kind' => 'Auth event kind must be 27235.']);
        }

        if (! is_int($event['created_at'])) {
            throw ValidationException::withMessages(['created_at' => 'The created_at field must be a unix timestamp integer.']);
        }

        $window = max(30, (int) config('nostr.auth_event_window_seconds', 300));
        if (abs(now()->timestamp - $event['created_at']) > $window) {
            throw ValidationException::withMessages(['created_at' => 'Auth event timestamp is outside the allowed freshness window.']);
        }

        $npub = $event['npub'] ?? null;
        if ($npub !== null) {
            if (! is_string($npub) || SecretRedactor::containsCustodialSecret($npub)) {
                throw ValidationException::withMessages(['npub' => 'Invalid npub value.']);
            }
            if ($npub !== '' && ! str_starts_with($npub, 'npub1')) {
                throw ValidationException::withMessages(['npub' => 'The npub must start with npub1.']);
            }
        }

        $challengeNonce = $this->extractChallengeNonce($event);
        if ($challengeNonce === null) {
            throw ValidationException::withMessages(['event' => 'The event does not contain a challenge nonce.']);
        }

        if (! $this->verifier->verify($event)) {
            throw ValidationException::withMessages(['event' => 'Invalid Nostr event signature.']);
        }

        return DB::transaction(function () use ($challengeNonce, $pubkey, $npub) {
            $challenge = AuthChallenge::query()
                ->where('nonce', $challengeNonce)
                ->lockForUpdate()
                ->first();

            if ($challenge === null || $challenge->used_at !== null) {
                throw ValidationException::withMessages(['nonce' => 'Challenge not found or already used.']);
            }

            if ($challenge->expires_at->isPast()) {
                throw ValidationException::withMessages(['nonce' => 'Challenge has expired.']);
            }

            $consumed = AuthChallenge::query()
                ->whereKey($challenge->id)
                ->whereNull('used_at')
                ->update(['used_at' => now()]);

            if ($consumed !== 1) {
                throw ValidationException::withMessages(['nonce' => 'Challenge has already been used.']);
            }

            return User::query()->firstOrCreate(
                ['pubkey' => strtolower($pubkey)],
                ['npub' => is_string($npub) && $npub !== '' ? $npub : null],
            );
        });
    }

    private function extractChallengeNonce(array $event): ?string
    {
        foreach ((array) $event['tags'] as $tag) {
            if (is_array($tag) && ($tag[0] ?? null) === 'challenge' && isset($tag[1]) && is_string($tag[1]) && $tag[1] !== '') {
                return $tag[1];
            }
        }

        $contentNonce = trim((string) $event['content']);
        if ($contentNonce !== '' && AuthChallenge::query()->where('nonce', $contentNonce)->exists()) {
            return $contentNonce;
        }

        return null;
    }
}
