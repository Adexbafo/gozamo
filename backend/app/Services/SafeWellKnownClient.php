<?php

namespace App\Services;

use Illuminate\Support\Facades\Http;

/**
 * SSRF-hardened HTTP client for outbound /.well-known/ lookups (nostr.json & lnurlp).
 *
 * Enforces:
 * - HTTPS only (port 443 default only, no userinfo)
 * - Valid DNS hostnames only (blocks IP literals, localhost, .local, .internal)
 * - DNS resolution check blocking private, loopback, link-local, CGNAT, multicast,
 *   unspecified, documentation, and reserved IPv4 & IPv6 addresses (incl. IPv4-mapped IPv6)
 * - No HTTP redirects
 * - Short connect & read timeouts
 * - Strict response byte-size limit
 */
class SafeWellKnownClient
{
    /** @var callable(string): list<string> */
    private $dnsResolver;

    /**
     * @param  (callable(string): list<string>)|null  $dnsResolver
     */
    public function __construct(?callable $dnsResolver = null)
    {
        $this->dnsResolver = $dnsResolver ?? [$this, 'resolveHostIps'];
    }

    /**
     * @return array{ok: bool, data?: array<string, mixed>, error?: string}
     */
    public function fetchJson(string $url): array
    {
        $validationError = $this->validateOutboundUrl($url);
        if ($validationError !== null) {
            return ['ok' => false, 'error' => $validationError];
        }

        $timeout = max(1, (int) config('nostr.well_known_timeout_seconds', 4));
        $connectTimeout = max(1, (int) config('nostr.well_known_connect_timeout_seconds', 2));
        $maxBytes = max(1024, (int) config('nostr.well_known_max_bytes', 65536));

        try {
            $response = Http::withOptions([
                'allow_redirects' => false,
                'verify' => true,
                'connect_timeout' => $connectTimeout,
                'timeout' => $timeout,
            ])
                ->withHeaders([
                    'Accept' => 'application/json',
                    'User-Agent' => 'GoZaMo/1.0 (+https://github.com/Adexbafo/gozamo)',
                ])
                ->get($url);
        } catch (\Throwable) {
            return ['ok' => false, 'error' => 'Outbound HTTPS request failed or timed out.'];
        }

        if ($response->redirect()) {
            return ['ok' => false, 'error' => 'Redirects are disallowed for /.well-known/ lookups.'];
        }

        if (! $response->successful()) {
            return ['ok' => false, 'error' => 'Remote endpoint returned HTTP '.$response->status().'.'];
        }

        $contentLength = $response->header('Content-Length');
        if ($contentLength !== '' && ctype_digit($contentLength) && (int) $contentLength > $maxBytes) {
            return ['ok' => false, 'error' => 'Remote response exceeds maximum allowed size.'];
        }

        $body = $response->body();
        if (strlen($body) > $maxBytes) {
            return ['ok' => false, 'error' => 'Remote response exceeds maximum allowed size.'];
        }

        try {
            $decoded = json_decode($body, true, 16, JSON_THROW_ON_ERROR);
        } catch (\JsonException) {
            return ['ok' => false, 'error' => 'Remote endpoint did not return valid JSON.'];
        }

        if (! is_array($decoded)) {
            return ['ok' => false, 'error' => 'Remote JSON payload must be an object.'];
        }

        return ['ok' => true, 'data' => $decoded];
    }

    /**
     * Validates an outbound HTTPS URL for SSRF safety (without issuing a request).
     */
    public function validateOutboundUrl(string $url): ?string
    {
        if ($url === '' || preg_match('/[\x00-\x1F\x7F]/', $url) === 1) {
            return 'URL contains invalid control characters.';
        }

        if (strlen($url) > 2048) {
            return 'URL exceeds maximum length.';
        }

        $parts = parse_url($url);
        if (! is_array($parts)) {
            return 'Malformed URL.';
        }

        $scheme = strtolower((string) ($parts['scheme'] ?? ''));
        if ($scheme !== 'https') {
            return 'Only HTTPS URLs are permitted.';
        }

        if (isset($parts['user']) || isset($parts['pass'])) {
            return 'URL userinfo credentials are not permitted.';
        }

        if (isset($parts['port']) && (int) $parts['port'] !== 443) {
            return 'Only standard HTTPS port 443 is permitted.';
        }

        $host = strtolower(rtrim((string) ($parts['host'] ?? ''), '.'));
        if ($host === '') {
            return 'URL is missing a host.';
        }

        // Strip brackets around IPv6 literal if supplied
        $unbracketed = trim($host, '[]');
        if (filter_var($unbracketed, FILTER_VALIDATE_IP) !== false) {
            return 'Direct IP literal URLs are blocked.';
        }

        if ($host === 'localhost'
            || str_ends_with($host, '.localhost')
            || str_ends_with($host, '.local')
            || str_ends_with($host, '.internal')
            || str_ends_with($host, '.arpa')
        ) {
            return 'Local or internal hostnames are blocked.';
        }

        if (preg_match('/^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/', $host) !== 1) {
            return 'Invalid domain hostname.';
        }

        $ips = ($this->dnsResolver)($host);
        if ($ips === []) {
            return 'Hostname could not be resolved.';
        }

        foreach ($ips as $ip) {
            if (! $this->isPublicRoutableIp($ip)) {
                return 'Hostname resolves to a blocked private, loopback, link-local, or reserved IP address.';
            }
        }

        return null;
    }

    /**
     * Validates a profile avatar or team crest URL (HTTPS-only, SSRF-checked, no control chars).
     */
    public function validateHttpsMediaUrl(string $url): ?string
    {
        return $this->validateOutboundUrl(trim($url));
    }

    /**
     * Fetches NIP-11 relay metadata strictly over wss:// -> https:// with SSRF checks,
     * short timeouts, no redirects, and strict response-size limits.
     *
     * @return array{ok: bool, data?: array<string, mixed>, error?: string}
     */
    public function fetchRelayMetadata(string $relayUrl): array
    {
        $trimmed = trim($relayUrl);
        if ($trimmed === '' || preg_match('/[\x00-\x1F\x7F]/', $trimmed) === 1) {
            return ['ok' => false, 'error' => 'Relay URL contains invalid control characters.'];
        }

        $parts = parse_url($trimmed);
        if (! is_array($parts) || strtolower((string) ($parts['scheme'] ?? '')) !== 'wss') {
            return ['ok' => false, 'error' => 'Only wss:// relay URLs are permitted.'];
        }

        $httpsUrl = 'https://'.substr($trimmed, 6);
        $validationError = $this->validateOutboundUrl($httpsUrl);
        if ($validationError !== null) {
            return ['ok' => false, 'error' => $validationError];
        }

        $timeout = max(1, (int) config('nostr.well_known_timeout_seconds', 4));
        $connectTimeout = max(1, (int) config('nostr.well_known_connect_timeout_seconds', 2));
        $maxBytes = max(1024, (int) config('nostr.well_known_max_bytes', 65536));

        try {
            $response = Http::withOptions([
                'allow_redirects' => false,
                'verify' => true,
                'connect_timeout' => $connectTimeout,
                'timeout' => $timeout,
            ])
                ->withHeaders([
                    'Accept' => 'application/nostr+json',
                    'User-Agent' => 'GoZaMo/1.0 (+https://github.com/Adexbafo/gozamo)',
                ])
                ->get($httpsUrl);
        } catch (\Throwable) {
            return ['ok' => false, 'error' => 'Relay metadata request failed or timed out.'];
        }

        if ($response->redirect()) {
            return ['ok' => false, 'error' => 'Redirects are disallowed for relay metadata lookups.'];
        }

        if (! $response->successful()) {
            return ['ok' => false, 'error' => 'Relay returned HTTP '.$response->status().'.'];
        }

        $body = $response->body();
        if (strlen($body) > $maxBytes) {
            return ['ok' => false, 'error' => 'Relay metadata response exceeds maximum allowed size.'];
        }

        try {
            $decoded = json_decode($body, true, 16, JSON_THROW_ON_ERROR);
        } catch (\JsonException) {
            return ['ok' => false, 'error' => 'Relay metadata payload is not valid JSON.'];
        }

        if (! is_array($decoded)) {
            return ['ok' => false, 'error' => 'Relay metadata must be a JSON object.'];
        }

        return ['ok' => true, 'data' => $decoded];
    }

    /**
     * Parses and validates a `name@domain` identifier (NIP-05 or lud16).
     *
     * @return array{name: string, domain: string}|null
     */
    public static function parseIdentifier(string $identifier): ?array
    {
        $trimmed = strtolower(trim($identifier));
        $parts = explode('@', $trimmed);
        if (count($parts) !== 2) {
            return null;
        }

        [$name, $domain] = $parts;
        if (preg_match('/^[a-z0-9._-]{1,64}$/', $name) !== 1) {
            return null;
        }

        if ($domain === '' || str_contains($domain, ':') || str_contains($domain, '/')) {
            return null;
        }

        return ['name' => $name, 'domain' => $domain];
    }

    public function isPublicRoutableIp(string $ip): bool
    {
        $trimmed = trim($ip, '[]');
        if (filter_var($trimmed, FILTER_VALIDATE_IP) === false) {
            return false;
        }

        // Handle IPv4-mapped IPv6 addresses (e.g., ::ffff:127.0.0.1)
        if (filter_var($trimmed, FILTER_VALIDATE_IP, FILTER_FLAG_IPV6) !== false) {
            $packed = inet_pton($trimmed);
            if ($packed === false || strlen($packed) !== 16) {
                return false;
            }
            if (substr($packed, 0, 12) === "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\xff") {
                $v4 = inet_ntop(substr($packed, 12, 4));
                if ($v4 === false) {
                    return false;
                }

                return $this->isPublicRoutableIp($v4);
            }

            // Explicit checks for ::, ::1, fc00::/7 (ULA), fe80::/10 (link-local), ff00::/8 (multicast), 2001:db8::/32 (docs)
            $firstByte = ord($packed[0]);
            $secondByte = ord($packed[1]);
            if ($trimmed === '::' || $trimmed === '::1') {
                return false;
            }
            if (($firstByte & 0xFE) === 0xFC) {
                return false;
            }
            if ($firstByte === 0xFE && ($secondByte & 0xC0) === 0x80) {
                return false;
            }
            if ($firstByte === 0xFF) {
                return false;
            }
            if ($firstByte === 0x20 && $secondByte === 0x01 && ord($packed[2]) === 0x0D && ord($packed[3]) === 0xB8) {
                return false;
            }

            return filter_var($trimmed, FILTER_VALIDATE_IP, FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE) !== false;
        }

        // IPv4: reject private, reserved, loopback, link-local, CGNAT (100.64.0.0/10), multicast, docs
        if (filter_var($trimmed, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4 | FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE) === false) {
            return false;
        }

        $long = ip2long($trimmed);
        if ($long === false) {
            return false;
        }
        $unsigned = (int) sprintf('%u', $long);

        $blockedCidrs = [
            ['0.0.0.0', 8],
            ['10.0.0.0', 8],
            ['100.64.0.0', 10],
            ['127.0.0.0', 8],
            ['169.254.0.0', 16],
            ['172.16.0.0', 12],
            ['192.0.0.0', 24],
            ['192.0.2.0', 24],
            ['192.168.0.0', 16],
            ['198.18.0.0', 15],
            ['198.51.100.0', 24],
            ['203.0.113.0', 24],
            ['224.0.0.0', 4],
            ['240.0.0.0', 4],
        ];

        foreach ($blockedCidrs as [$network, $prefix]) {
            $netLong = (int) sprintf('%u', ip2long($network));
            $mask = $prefix === 0 ? 0 : ((-1 << (32 - $prefix)) & 0xFFFFFFFF);
            if (($unsigned & $mask) === ($netLong & $mask)) {
                return false;
            }
        }

        return true;
    }

    /**
     * @return list<string>
     */
    private function resolveHostIps(string $host): array
    {
        $ips = [];
        $records = @dns_get_record($host, DNS_A | DNS_AAAA);
        if (is_array($records)) {
            foreach ($records as $record) {
                if (isset($record['ip']) && is_string($record['ip'])) {
                    $ips[] = $record['ip'];
                }
                if (isset($record['ipv6']) && is_string($record['ipv6'])) {
                    $ips[] = $record['ipv6'];
                }
            }
        }

        if ($ips === []) {
            $fallback = @gethostbynamel($host);
            if (is_array($fallback)) {
                $ips = $fallback;
            }
        }

        return array_values(array_unique($ips));
    }
}
