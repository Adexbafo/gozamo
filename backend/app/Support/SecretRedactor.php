<?php

namespace App\Support;

/**
 * Ensures zero-custody hygiene by detecting and redacting Nostr private keys,
 * NWC connection URIs, bunker URIs, bearer tokens, and seed-like inputs.
 */
final class SecretRedactor
{
    private const SENSITIVE_KEYS = [
        'nsec',
        'nwc',
        'nwc_uri',
        'mnemonic',
        'seed',
        'seed_phrase',
        'private_key',
        'secret',
        'authorization',
        'token',
        'bearer',
        'sig',
    ];

    public static function containsCustodialSecret(string $value): bool
    {
        $lower = strtolower($value);

        if (str_contains($lower, 'nostr+walletconnect://')) {
            return true;
        }
        if (str_contains($lower, 'bunker://') || str_contains($lower, 'nostrconnect://')) {
            return true;
        }
        if (preg_match('/\bnsec1[02-9ac-hj-np-z]{10,}\b/i', $value) === 1) {
            return true;
        }

        // Detect obvious 12/24-word mnemonic patterns submitted into address fields
        $words = preg_split('/\s+/', trim($value)) ?: [];
        if (in_array(count($words), [12, 15, 18, 21, 24], true)) {
            $allLowerAlpha = true;
            foreach ($words as $w) {
                if (preg_match('/^[a-z]{3,10}$/', $w) !== 1) {
                    $allLowerAlpha = false;
                    break;
                }
            }
            if ($allLowerAlpha) {
                return true;
            }
        }

        return false;
    }

    public static function redactString(string $input): string
    {
        $patterns = [
            '/nostr\+walletconnect:\/\/[^\s"\'<>]+/i' => 'nostr+walletconnect://[REDACTED]',
            '/bunker:\/\/[^\s"\'<>]+/i' => 'bunker://[REDACTED]',
            '/nostrconnect:\/\/[^\s"\'<>]+/i' => 'nostrconnect://[REDACTED]',
            '/\bnsec1[02-9ac-hj-np-z]{8,}\b/i' => 'nsec1[REDACTED]',
            '/Bearer\s+[A-Za-z0-9\-._~+\/=|]+/i' => 'Bearer [REDACTED]',
            '/Nostr\s+[A-Za-z0-9+\/=_-]{16,}/i' => 'Nostr [REDACTED]',
        ];

        $output = $input;
        foreach ($patterns as $pattern => $replacement) {
            $output = (string) preg_replace($pattern, $replacement, $output);
        }

        return $output;
    }

    /**
     * @param  array<mixed>  $data
     * @return array<mixed>
     */
    public static function redactArray(array $data): array
    {
        $clean = [];
        foreach ($data as $key => $value) {
            if (is_string($key) && in_array(strtolower($key), self::SENSITIVE_KEYS, true)) {
                $clean[$key] = '[REDACTED]';

                continue;
            }

            if (is_array($value)) {
                $clean[$key] = self::redactArray($value);
            } elseif (is_string($value)) {
                $clean[$key] = self::redactString($value);
            } else {
                $clean[$key] = $value;
            }
        }

        return $clean;
    }
}
