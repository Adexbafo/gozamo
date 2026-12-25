<?php

namespace App\Services;

/**
 * Verifies NIP-05 identifiers against https://<domain>/.well-known/nostr.json?name=<name>
 * using the SSRF-hardened SafeWellKnownClient.
 */
class Nip05VerificationService
{
    public function __construct(private readonly SafeWellKnownClient $client) {}

    /**
     * @return array{verified: bool, status: string, nip05: string, matched_pubkey?: string, error?: string}
     */
    public function verify(string $nip05, string $expectedHexPubkey): array
    {
        $normalized = strtolower(trim($nip05));
        $parsed = SafeWellKnownClient::parseIdentifier($normalized);
        if ($parsed === null) {
            return [
                'verified' => false,
                'status' => 'failed',
                'nip05' => $normalized,
                'error' => 'Invalid NIP-05 identifier format (expected name@domain).',
            ];
        }

        $url = sprintf(
            'https://%s/.well-known/nostr.json?name=%s',
            $parsed['domain'],
            rawurlencode($parsed['name']),
        );

        $result = $this->client->fetchJson($url);
        if (! $result['ok']) {
            return [
                'verified' => false,
                'status' => 'failed',
                'nip05' => $normalized,
                'error' => $result['error'] ?? 'NIP-05 lookup failed.',
            ];
        }

        $data = $result['data'] ?? [];
        if (! isset($data['names']) || ! is_array($data['names'])) {
            return [
                'verified' => false,
                'status' => 'failed',
                'nip05' => $normalized,
                'error' => 'nostr.json is missing a valid names object.',
            ];
        }

        $lowerNames = [];
        foreach ($data['names'] as $key => $val) {
            if (is_string($key) && is_string($val)) {
                $lowerNames[strtolower($key)] = strtolower(trim($val));
            }
        }

        $returnedPubkey = $lowerNames[$parsed['name']] ?? null;
        if ($returnedPubkey === null || preg_match('/^[0-9a-f]{64}$/', $returnedPubkey) !== 1) {
            return [
                'verified' => false,
                'status' => 'failed',
                'nip05' => $normalized,
                'error' => 'NIP-05 name not found or returned an invalid pubkey.',
            ];
        }

        if (! hash_equals(strtolower($expectedHexPubkey), $returnedPubkey)) {
            return [
                'verified' => false,
                'status' => 'failed',
                'nip05' => $normalized,
                'error' => 'NIP-05 pubkey does not match the authenticated Nostr pubkey.',
            ];
        }

        return [
            'verified' => true,
            'status' => 'verified',
            'nip05' => $normalized,
            'matched_pubkey' => $returnedPubkey,
        ];
    }
}
