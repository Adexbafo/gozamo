<?php

namespace App\Services;

use App\Contracts\NostrEventVerifierInterface;
use App\Support\Bip340;

class SchnorrNostrEventVerifier implements NostrEventVerifierInterface
{
    public function verify(array $event): bool
    {
        $id = self::computeEventId($event);
        if ($id === null) {
            return false;
        }

        if (isset($event['id'])) {
            if (! is_string($event['id']) || preg_match('/^[0-9a-f]{64}$/i', $event['id']) !== 1) {
                return false;
            }
            if (! hash_equals($id, strtolower($event['id']))) {
                return false;
            }
        }

        $pubkey = strtolower((string) $event['pubkey']);
        $sig = strtolower((string) $event['sig']);
        $msg = hex2bin($id);
        if ($msg === false) {
            return false;
        }

        return Bip340::verify($msg, $pubkey, $sig);
    }

    /**
     * Computes the canonical NIP-01 event ID (SHA-256 hex digest).
     */
    public static function computeEventId(array $event): ?string
    {
        foreach (['pubkey', 'sig', 'created_at', 'kind', 'tags', 'content'] as $field) {
            if (! array_key_exists($field, $event)) {
                return null;
            }
        }

        if (! is_string($event['pubkey']) || preg_match('/^[0-9a-f]{64}$/i', $event['pubkey']) !== 1) {
            return null;
        }
        if (! is_string($event['sig']) || preg_match('/^[0-9a-f]{128}$/i', $event['sig']) !== 1) {
            return null;
        }
        if (! is_int($event['created_at']) || ! is_int($event['kind'])) {
            return null;
        }
        if (! is_array($event['tags']) || ! is_string($event['content'])) {
            return null;
        }

        $normalizedTags = [];
        foreach ($event['tags'] as $tag) {
            if (! is_array($tag)) {
                return null;
            }
            $row = [];
            foreach ($tag as $item) {
                if (! is_string($item)) {
                    return null;
                }
                $row[] = $item;
            }
            $normalizedTags[] = $row;
        }

        try {
            $payload = json_encode([
                0,
                strtolower($event['pubkey']),
                $event['created_at'],
                $event['kind'],
                $normalizedTags,
                $event['content'],
            ], JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR);
        } catch (\JsonException) {
            return null;
        }

        return hash('sha256', $payload);
    }
}
