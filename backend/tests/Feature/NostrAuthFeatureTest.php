<?php

namespace Tests\Feature;

use App\Models\AuthChallenge;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class NostrAuthFeatureTest extends TestCase
{
    use RefreshDatabase;

    public function test_challenge_verify_and_me_flow(): void
    {
        $challenge = $this->postJson('/api/v1/auth/challenge')->assertOk()->json();
        $nonce = $challenge['nonce'];
        $pubkey = str_repeat('b', 64);

        $verify = $this->postJson('/api/v1/auth/verify', [
            'pubkey' => $pubkey,
            'sig' => str_repeat('c', 128),
            'created_at' => now()->timestamp,
            'kind' => 27235,
            'tags' => [['challenge', $nonce]],
            'content' => $nonce,
            'npub' => 'npub1test',
        ]);
        $verify->assertOk()->assertJsonStructure(['token', 'user']);

        $this->withToken($verify->json('token'))
            ->getJson('/api/v1/me')
            ->assertOk()
            ->assertJsonPath('user.pubkey', $pubkey);

        $this->assertNotNull(AuthChallenge::where('nonce', $nonce)->firstOrFail()->used_at);
    }
}
