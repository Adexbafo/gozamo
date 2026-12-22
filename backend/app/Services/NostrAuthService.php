<?php

namespace App\Services;

use App\Contracts\NostrEventVerifierInterface;
use App\Models\AuthChallenge;
use App\Models\User;
use Illuminate\Validation\ValidationException;

class NostrAuthService
{
    public function __construct(private NostrEventVerifierInterface $verifier) {}

    public function verify(array $event): User
    {
        foreach (['pubkey', 'sig', 'created_at', 'kind', 'tags', 'content'] as $field) {
            if (! array_key_exists($field, $event)) {
                throw ValidationException::withMessages(['event' => 'The signed Nostr event is incomplete.']);
            }
        }

        if (! preg_match('/^[a-f0-9]{64}$/i', (string) $event['pubkey'])) {
            throw ValidationException::withMessages(['pubkey' => 'The pubkey must be 64 hexadecimal characters.']);
        }

        $challengeNonce = $this->extractChallengeNonce($event);
        if ($challengeNonce === null) {
            throw ValidationException::withMessages(['event' => 'The event does not contain a challenge nonce.']);
        }

        $challenge = AuthChallenge::query()
            ->where('nonce', $challengeNonce)
            ->whereNull('used_at')
            ->first();

        if ($challenge === null) {
            throw ValidationException::withMessages(['nonce' => 'Challenge not found or already used.']);
        }
        if ($challenge->expires_at->isPast()) {
            throw ValidationException::withMessages(['nonce' => 'Challenge has expired.']);
        }
        if (! $this->verifier->verify($event)) {
            throw ValidationException::withMessages(['event' => 'Invalid Nostr event signature.']);
        }

        $challenge->update(['used_at' => now()]);

        $npub = is_string($event['npub'] ?? null) ? $event['npub'] : null;

        return User::query()->firstOrCreate(
            ['pubkey' => strtolower((string) $event['pubkey'])],
            ['npub' => $npub],
        );
    }

    private function extractChallengeNonce(array $event): ?string
    {
        $contentNonce = trim((string) $event['content']);
        if ($contentNonce !== '' && AuthChallenge::query()->where('nonce', $contentNonce)->exists()) {
            return $contentNonce;
        }
        foreach ((array) $event['tags'] as $tag) {
            if (is_array($tag) && ($tag[0] ?? null) === 'challenge' && isset($tag[1])) {
                return (string) $tag[1];
            }
        }

        return null;
    }
}
