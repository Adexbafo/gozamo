<?php

namespace App\Services;

/**
 * Resolves claim payout destinations using the deterministic fallback order:
 *  1. User's explicit `lud16` Lightning Address (validated via /.well-known/lnurlp/<name>).
 *  2. If only `nip05` is present, probe /.well-known/lnurlp/<name> and use ONLY if valid.
 *  3. Clean manual fallback requesting `lud16`, a BOLT11 invoice, or optional Monero subaddress.
 */
class PayoutRoutingService
{
    public function __construct(private readonly SafeWellKnownClient $client) {}

    /**
     * @return array{
     *     route: string,
     *     rail: string|null,
     *     source: string,
     *     destination: string|null,
     *     is_payable: bool,
     *     callback?: string,
     *     min_sendable_msat?: int,
     *     max_sendable_msat?: int,
     *     fallback_options: list<string>,
     *     message: string,
     * }
     */
    public function resolve(?string $lud16, ?string $nip05): array
    {
        $cleanLud16 = $lud16 !== null ? strtolower(trim($lud16)) : '';
        if ($cleanLud16 !== '') {
            $probe = $this->probeLnurlPay($cleanLud16);
            if ($probe['ok']) {
                return [
                    'route' => 'lud16',
                    'rail' => 'sats',
                    'source' => 'Explicit Lightning Address (lud16)',
                    'destination' => $cleanLud16,
                    'is_payable' => true,
                    'callback' => $probe['callback'],
                    'min_sendable_msat' => $probe['min_sendable_msat'],
                    'max_sendable_msat' => $probe['max_sendable_msat'],
                    'fallback_options' => ['lud16', 'bolt11', 'xmr'],
                    'message' => 'Payout will route to your explicit Lightning Address (lud16).',
                ];
            }
        }

        $cleanNip05 = $nip05 !== null ? strtolower(trim($nip05)) : '';
        if ($cleanNip05 !== '') {
            $probe = $this->probeLnurlPay($cleanNip05);
            if ($probe['ok']) {
                return [
                    'route' => 'nip05_lnurlp',
                    'rail' => 'sats',
                    'source' => 'NIP-05 LNURL-pay endpoint',
                    'destination' => $cleanNip05,
                    'is_payable' => true,
                    'callback' => $probe['callback'],
                    'min_sendable_msat' => $probe['min_sendable_msat'],
                    'max_sendable_msat' => $probe['max_sendable_msat'],
                    'fallback_options' => ['lud16', 'bolt11', 'xmr'],
                    'message' => 'No lud16 set; resolved a valid LNURL-pay endpoint from your NIP-05 identifier.',
                ];
            }
        }

        return [
            'route' => 'manual_fallback',
            'rail' => null,
            'source' => 'Manual destination required',
            'destination' => null,
            'is_payable' => false,
            'fallback_options' => ['lud16', 'bolt11', 'xmr'],
            'message' => 'No payable Lightning Address or NIP-05 LNURL-pay endpoint found. Enter a Lightning Address (lud16), BOLT11 invoice, or optional Monero subaddress.',
        ];
    }

    /**
     * Probes https://<domain>/.well-known/lnurlp/<name> and validates the LNURL-pay JSON schema.
     *
     * @return array{ok: bool, callback?: string, min_sendable_msat?: int, max_sendable_msat?: int, error?: string}
     */
    public function probeLnurlPay(string $identifier): array
    {
        $parsed = SafeWellKnownClient::parseIdentifier($identifier);
        if ($parsed === null) {
            return ['ok' => false, 'error' => 'Invalid Lightning Address format.'];
        }

        $url = sprintf(
            'https://%s/.well-known/lnurlp/%s',
            $parsed['domain'],
            rawurlencode($parsed['name']),
        );

        $result = $this->client->fetchJson($url);
        if (! $result['ok']) {
            return ['ok' => false, 'error' => $result['error'] ?? 'LNURL-pay probe failed.'];
        }

        $data = $result['data'] ?? [];
        if (($data['tag'] ?? null) !== 'payRequest') {
            return ['ok' => false, 'error' => 'LNURL-pay response missing tag=payRequest.'];
        }

        $callback = $data['callback'] ?? null;
        if (! is_string($callback) || $callback === '') {
            return ['ok' => false, 'error' => 'LNURL-pay response missing callback URL.'];
        }

        $callbackError = $this->client->validateOutboundUrl($callback);
        if ($callbackError !== null) {
            return ['ok' => false, 'error' => 'LNURL-pay callback URL rejected: '.$callbackError];
        }

        $minSendable = $data['minSendable'] ?? null;
        $maxSendable = $data['maxSendable'] ?? null;
        if (! is_int($minSendable) || ! is_int($maxSendable) || $minSendable <= 0 || $maxSendable < $minSendable) {
            return ['ok' => false, 'error' => 'LNURL-pay response has invalid minSendable/maxSendable bounds.'];
        }

        if (! isset($data['metadata']) || ! is_string($data['metadata'])) {
            return ['ok' => false, 'error' => 'LNURL-pay response is missing metadata.'];
        }

        return [
            'ok' => true,
            'callback' => $callback,
            'min_sendable_msat' => $minSendable,
            'max_sendable_msat' => $maxSendable,
        ];
    }
}
