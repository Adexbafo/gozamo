<?php

namespace Tests\Feature;

use App\Contracts\NostrEventVerifierInterface;
use App\Models\Fixture;
use App\Models\User;
use App\Services\SchnorrNostrEventVerifier;
use App\Support\SecretRedactor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Laravel\Sanctum\Sanctum;
use Tests\Support\Bip340Signer;
use Tests\TestCase;

class Nip98SecurityFeatureTest extends TestCase
{
    use RefreshDatabase;

    private const TEST_SECRET = '0000000000000000000000000000000000000000000000000000000000000003';

    protected function setUp(): void
    {
        parent::setUp();
        Cache::flush();
        config(['nostr.mock_verification' => false]);
    }

    public function test_default_verifier_is_real_schnorr_and_rejects_spoofed_signature(): void
    {
        $verifier = app(NostrEventVerifierInterface::class);
        $this->assertInstanceOf(SchnorrNostrEventVerifier::class, $verifier);

        $event = Bip340Signer::signedEvent(self::TEST_SECRET, 27235, [['u', 'http://localhost/api/v1/me'], ['method', 'GET']]);
        $this->assertTrue($verifier->verify($event));

        // Flip one hex char in the signature
        $tampered = $event;
        $tampered['sig'] = ($event['sig'][0] === '0' ? '1' : '0').substr($event['sig'], 1);
        $this->assertFalse($verifier->verify($tampered));
    }

    public function test_valid_nip98_request_authenticates_and_replays_are_blocked(): void
    {
        $url = url('/api/v1/me');
        $header = Bip340Signer::nip98Header(self::TEST_SECRET, $url, 'GET');
        $expectedPubkey = Bip340Signer::pubkeyHex(self::TEST_SECRET);

        $this->withHeader('Authorization', $header)
            ->getJson('/api/v1/me')
            ->assertOk()
            ->assertJsonPath('user.pubkey', $expectedPubkey);

        // Replay of the exact same signed event must fail
        $this->withHeader('Authorization', $header)
            ->getJson('/api/v1/me')
            ->assertUnauthorized();
    }

    public function test_expired_nip98_event_is_rejected(): void
    {
        $url = url('/api/v1/me');
        $header = Bip340Signer::nip98Header(
            self::TEST_SECRET,
            $url,
            'GET',
            createdAt: now()->subSeconds(180)->timestamp,
        );

        $this->withHeader('Authorization', $header)
            ->getJson('/api/v1/me')
            ->assertUnauthorized();
    }

    public function test_wrong_url_tag_nip98_event_is_rejected(): void
    {
        $header = Bip340Signer::nip98Header(
            self::TEST_SECRET,
            url('/api/v1/claims'),
            'GET',
        );

        $this->withHeader('Authorization', $header)
            ->getJson('/api/v1/me')
            ->assertUnauthorized();
    }

    public function test_wrong_method_tag_nip98_event_is_rejected(): void
    {
        $header = Bip340Signer::nip98Header(
            self::TEST_SECRET,
            url('/api/v1/me'),
            'POST',
        );

        $this->withHeader('Authorization', $header)
            ->getJson('/api/v1/me')
            ->assertUnauthorized();
    }

    public function test_tampered_signature_nip98_event_is_rejected(): void
    {
        $url = url('/api/v1/me');
        $event = Bip340Signer::signedEvent(self::TEST_SECRET, 27235, [
            ['u', $url],
            ['method', 'GET'],
        ]);
        $event['sig'] = str_repeat('a', 128);
        $header = 'Nostr '.base64_encode((string) json_encode($event, JSON_UNESCAPED_SLASHES));

        $this->withHeader('Authorization', $header)
            ->getJson('/api/v1/me')
            ->assertUnauthorized();
    }

    public function test_mismatched_payload_hash_nip98_event_is_rejected(): void
    {
        $url = url('/api/v1/me');
        $header = Bip340Signer::nip98Header(
            self::TEST_SECRET,
            $url,
            'PATCH',
            rawBody: '{"lud16":"alice@example.com"}',
        );

        $this->withHeader('Authorization', $header)
            ->patchJson('/api/v1/me', ['lud16' => 'eve@evil.example'])
            ->assertUnauthorized();
    }

    public function test_sanctum_token_scope_is_enforced(): void
    {
        $user = User::create(['pubkey' => str_repeat('7', 64)]);
        Sanctum::actingAs($user, ['gozamo:read']);

        $this->getJson('/api/v1/me')->assertOk();
        $this->patchJson('/api/v1/me', ['lud16' => 'alice@example.com'])->assertForbidden();
    }

    public function test_payment_webhook_verifies_hmac_signature_when_secret_is_configured(): void
    {
        config(['nostr.payment_webhook_secret' => 'test-webhook-secret']);

        $fixture = Fixture::create([
            'league' => 'Test',
            'home_team' => 'Home',
            'away_team' => 'Away',
            'home_code' => 'HOM',
            'away_code' => 'AWA',
            'kickoff_at' => now()->addHour(),
            'status' => 'upcoming',
            'min_sats' => 500,
            'max_sats' => 5000,
            'fee_bps' => 700,
            'base_weight' => 1.0,
            'early_bonus_pct' => 10,
        ]);
        $user = User::create(['pubkey' => str_repeat('8', 64)]);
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
        ]);

        // Missing signature -> 401
        $this->postJson('/api/v1/webhooks/payments', ['prediction_id' => $prediction->id])
            ->assertUnauthorized();

        // Invalid signature -> 401
        $this->withHeader('X-GoZaMo-Signature', str_repeat('0', 64))
            ->postJson('/api/v1/webhooks/payments', ['prediction_id' => $prediction->id])
            ->assertUnauthorized();

        // Valid HMAC signature -> 200
        $payload = json_encode(['prediction_id' => $prediction->id]);
        $ts = (string) now()->timestamp;
        $sig = hash_hmac('sha256', $ts.'.'.$payload, 'test-webhook-secret');

        $this->call(
            'POST',
            '/api/v1/webhooks/payments',
            [],
            [],
            [],
            [
                'CONTENT_TYPE' => 'application/json',
                'HTTP_ACCEPT' => 'application/json',
                'HTTP_X_GOZAMO_TIMESTAMP' => $ts,
                'HTTP_X_GOZAMO_SIGNATURE' => $sig,
            ],
            (string) $payload,
        )->assertOk();

        $this->assertSame('active', $prediction->fresh()->payment_status);
    }

    public function test_secret_redactor_scrubs_custodial_secrets(): void
    {
        $nwc = 'nostr+walletconnect://abcdef123456?relay=wss://relay.example&secret=deadbeef';
        $nsec = 'nsec1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq';
        $redacted = SecretRedactor::redactString("uri=$nwc key=$nsec Bearer tok12345");

        $this->assertStringNotContainsString('deadbeef', $redacted);
        $this->assertStringNotContainsString('qqqqqqqqqq', $redacted);
        $this->assertStringNotContainsString('tok12345', $redacted);
        $this->assertTrue(SecretRedactor::containsCustodialSecret($nwc));
        $this->assertTrue(SecretRedactor::containsCustodialSecret($nsec));
    }
}
