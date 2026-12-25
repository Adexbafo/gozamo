<?php

namespace Tests\Feature;

use App\Models\AuthChallenge;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Support\Bip340Signer;
use Tests\TestCase;

class NostrAuthFeatureTest extends TestCase
{
    use RefreshDatabase;

    public function test_challenge_verify_and_me_flow(): void
    {
        $challenge = $this->postJson('/api/v1/auth/challenge')->assertOk()->json();
        $nonce = $challenge['nonce'];
        $secret = '0000000000000000000000000000000000000000000000000000000000000005';
        $event = Bip340Signer::signedEvent(
            $secret,
            27235,
            [['challenge', $nonce]],
            $nonce,
        );
        $pubkey = $event['pubkey'];

        $verify = $this->postJson('/api/v1/auth/verify', [
            ...$event,
            'npub' => 'npub1test',
        ]);
        $verify->assertOk()->assertJsonStructure(['token', 'abilities', 'user']);

        $this->withToken($verify->json('token'))
            ->getJson('/api/v1/me')
            ->assertOk()
            ->assertJsonPath('user.pubkey', $pubkey);

        $this->assertNotNull(AuthChallenge::where('nonce', $nonce)->firstOrFail()->used_at);

        // Reusing the same challenge must fail
        $this->postJson('/api/v1/auth/verify', [
            ...$event,
            'npub' => 'npub1test',
        ])->assertUnprocessable();
    }
}
