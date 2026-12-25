<?php

namespace Tests\Feature;

use App\Models\Fixture;
use App\Models\User;
use App\Services\Nip05VerificationService;
use App\Services\PayoutRoutingService;
use App\Services\SafeWellKnownClient;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Nip05AndPayoutRoutingFeatureTest extends TestCase
{
    use RefreshDatabase;

    private function bindPublicDns(string $ip = '93.184.216.34'): void
    {
        $client = new SafeWellKnownClient(fn (string $host) => [$ip]);
        $this->app->instance(SafeWellKnownClient::class, $client);
        $this->app->instance(Nip05VerificationService::class, new Nip05VerificationService($client));
        $this->app->instance(PayoutRoutingService::class, new PayoutRoutingService($client));
    }

    public function test_nip05_verification_matches_and_mismatches_pubkey(): void
    {
        $this->bindPublicDns();
        $pubkey = str_repeat('a', 64);
        $user = User::create(['pubkey' => $pubkey]);
        Sanctum::actingAs($user, ['*']);

        Http::fake([
            'https://example.com/.well-known/nostr.json?name=alice' => Http::response([
                'names' => ['alice' => $pubkey],
            ], 200),
            'https://example.com/.well-known/nostr.json?name=bob' => Http::response([
                'names' => ['bob' => str_repeat('f', 64)],
            ], 200),
        ]);

        $this->postJson('/api/v1/me/nip05/verify', ['nip05' => 'alice@example.com'])
            ->assertOk()
            ->assertJsonPath('verified', true)
            ->assertJsonPath('status', 'verified')
            ->assertJsonPath('user.nip05_status', 'verified');

        $this->postJson('/api/v1/me/nip05/verify', ['nip05' => 'bob@example.com'])
            ->assertUnprocessable()
            ->assertJsonPath('verified', false)
            ->assertJsonPath('status', 'failed')
            ->assertJsonPath('user.nip05_status', 'failed');
    }

    public function test_ssrf_blocks_http_loopback_link_local_private_ipv6_and_redirects(): void
    {
        $defaultClient = new SafeWellKnownClient(fn (string $host) => ['93.184.216.34']);
        $this->assertNotNull($defaultClient->validateOutboundUrl('http://example.com/.well-known/nostr.json'));
        $this->assertNotNull($defaultClient->validateOutboundUrl('https://127.0.0.1/.well-known/nostr.json'));
        $this->assertNotNull($defaultClient->validateOutboundUrl('https://169.254.169.254/latest/meta-data/'));
        $this->assertNotNull($defaultClient->validateOutboundUrl('https://localhost/.well-known/nostr.json'));
        $this->assertNotNull($defaultClient->validateOutboundUrl('https://[::1]/.well-known/nostr.json'));
        $this->assertNotNull($defaultClient->validateOutboundUrl('https://example.com:8443/.well-known/nostr.json'));

        // DNS returning blocked IPs must be rejected after resolution
        foreach (['127.0.0.1', '169.254.169.254', '10.0.0.5', '172.16.0.1', '192.168.1.10', '::1', 'fc00::1', 'fe80::1', '::ffff:127.0.0.1'] as $blockedIp) {
            $blockedClient = new SafeWellKnownClient(fn (string $host) => [$blockedIp]);
            $this->assertNotNull(
                $blockedClient->validateOutboundUrl('https://evil.example/.well-known/nostr.json'),
                "Expected IP {$blockedIp} to be blocked",
            );
        }

        // Redirects must be blocked
        Http::fake([
            'https://redirect.example/.well-known/nostr.json*' => Http::response('', 302, [
                'Location' => 'https://169.254.169.254/latest/meta-data/',
            ]),
            'https://huge.example/.well-known/nostr.json*' => Http::response(str_repeat('x', 70000), 200),
        ]);

        $redirectResult = $defaultClient->fetchJson('https://redirect.example/.well-known/nostr.json?name=alice');
        $this->assertFalse($redirectResult['ok']);

        $hugeResult = $defaultClient->fetchJson('https://huge.example/.well-known/nostr.json?name=alice');
        $this->assertFalse($hugeResult['ok']);
    }

    public function test_claim_payout_routing_follows_deterministic_fallback_order(): void
    {
        $this->bindPublicDns();
        $user = User::create([
            'pubkey' => str_repeat('c', 64),
            'lud16' => 'payme@wallet.example',
            'nip05' => 'alice@social.example',
        ]);
        Sanctum::actingAs($user, ['*']);

        Http::fake([
            'https://wallet.example/.well-known/lnurlp/payme' => Http::response([
                'tag' => 'payRequest',
                'callback' => 'https://wallet.example/lnurlp/callback',
                'minSendable' => 1000,
                'maxSendable' => 100000000,
                'metadata' => '[["text/plain","Pay Alice"]]',
            ], 200),
            'https://social.example/.well-known/lnurlp/alice' => Http::response([
                'tag' => 'payRequest',
                'callback' => 'https://social.example/lnurlp/callback',
                'minSendable' => 1000,
                'maxSendable' => 50000000,
                'metadata' => '[["text/plain","Alice NIP-05"]]',
            ], 200),
            'https://noaddr.example/.well-known/lnurlp/bob' => Http::response([], 404),
        ]);

        // 1. Explicit lud16 takes priority over nip05
        $this->getJson('/api/v1/claims/payout-route')
            ->assertOk()
            ->assertJsonPath('payout_route.route', 'lud16')
            ->assertJsonPath('payout_route.destination', 'payme@wallet.example')
            ->assertJsonPath('payout_route.is_payable', true);

        // 2. When only nip05 is set and valid LNURL-pay exists, use nip05_lnurlp
        $user->forceFill(['lud16' => null])->save();
        $this->getJson('/api/v1/claims/payout-route')
            ->assertOk()
            ->assertJsonPath('payout_route.route', 'nip05_lnurlp')
            ->assertJsonPath('payout_route.destination', 'alice@social.example')
            ->assertJsonPath('payout_route.is_payable', true);

        // 3. When neither resolves to a valid LNURL-pay endpoint, fall back cleanly
        $user->forceFill(['nip05' => 'bob@noaddr.example'])->save();
        $this->getJson('/api/v1/claims/payout-route')
            ->assertOk()
            ->assertJsonPath('payout_route.route', 'manual_fallback')
            ->assertJsonPath('payout_route.is_payable', false)
            ->assertJsonPath('payout_route.fallback_options', ['lud16', 'bolt11', 'xmr']);
    }

    public function test_profile_and_withdraw_reject_custodial_secrets(): void
    {
        $this->bindPublicDns();
        $fixture = Fixture::create([
            'league' => 'Test',
            'home_team' => 'Home',
            'away_team' => 'Away',
            'home_code' => 'HOM',
            'away_code' => 'AWA',
            'kickoff_at' => now()->subHour(),
            'status' => 'settled',
            'min_sats' => 500,
            'max_sats' => 5000,
            'fee_bps' => 700,
            'base_weight' => 1.0,
            'early_bonus_pct' => 10,
        ]);
        $user = User::create(['pubkey' => str_repeat('5', 64)]);
        $prediction = $user->predictions()->create([
            'fixture_id' => $fixture->id,
            'side' => 'home',
            'rail' => 'sats',
            'stake_sats' => 1000,
            'fee_bps' => 700,
            'fee_sats' => 70,
            'net_pool_sats' => 930,
            'match_weight' => 1.0,
            'early_bonus_pct' => 10,
            'effective_weight' => 1.1,
            'payment_status' => 'won',
            'claim_status' => 'pending_claim',
            'payout_sats' => 1395,
        ]);
        Sanctum::actingAs($user, ['*']);

        $this->patchJson('/api/v1/me', [
            'lud16' => 'nostr+walletconnect://abcdef?relay=wss://r.example&secret=1234',
        ])->assertUnprocessable();

        $this->postJson("/api/v1/claims/{$prediction->id}/withdraw", [
            'rail' => 'sats',
            'destination' => 'nsec1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq',
        ])->assertUnprocessable();
    }
}
