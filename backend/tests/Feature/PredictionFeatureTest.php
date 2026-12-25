<?php

namespace Tests\Feature;

use App\Models\Fixture;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class PredictionFeatureTest extends TestCase
{
    use RefreshDatabase;

    public function test_prediction_enforces_limits_and_locks_snapshot(): void
    {
        $fixture = Fixture::create([
            'league' => 'Test League', 'home_team' => 'Home', 'away_team' => 'Away',
            'home_code' => 'HOM', 'away_code' => 'AWA', 'kickoff_at' => now()->addHour(),
            'status' => 'upcoming', 'min_sats' => 500, 'max_sats' => 5000,
            'fee_bps' => 750, 'base_weight' => 1.1250, 'early_bonus_pct' => 12,
        ]);
        $user = User::create(['pubkey' => str_repeat('d', 64)]);
        Sanctum::actingAs($user, ['*']);

        $this->postJson("/api/v1/fixtures/{$fixture->id}/predictions", [
            'side' => 'home', 'rail' => 'sats', 'stake_sats' => 499,
        ])->assertUnprocessable();

        $response = $this->postJson("/api/v1/fixtures/{$fixture->id}/predictions", [
            'side' => 'away', 'rail' => 'sats', 'stake_sats' => 2400,
        ])->assertCreated();
        $response->assertJsonStructure(['prediction_id', 'payment_rail', 'payment_request', 'breakdown']);

        $prediction = $user->predictions()->firstOrFail();
        $this->assertSame(750, $prediction->fee_bps);
        $this->assertSame(180, $prediction->fee_sats);
        $this->assertSame(2220, $prediction->net_pool_sats);
        $this->assertEqualsWithDelta(1.2600, (float) $prediction->effective_weight, 0.0001);
    }

    public function test_payment_webhook_activates_prediction_once(): void
    {
        $fixture = Fixture::create([
            'league' => 'Test', 'home_team' => 'Home', 'away_team' => 'Away',
            'home_code' => 'HOM', 'away_code' => 'AWA', 'kickoff_at' => now()->addHour(),
            'status' => 'upcoming', 'min_sats' => 500, 'max_sats' => 5000,
            'fee_bps' => 700, 'base_weight' => 1.0, 'early_bonus_pct' => 10,
        ]);
        $user = User::create(['pubkey' => str_repeat('e', 64)]);
        $prediction = $user->predictions()->create([
            'fixture_id' => $fixture->id, 'side' => 'home', 'rail' => 'sats', 'stake_sats' => 1000,
            'fee_bps' => 700, 'fee_sats' => 70, 'net_pool_sats' => 930,
            'match_weight' => 1.0, 'early_bonus_pct' => 10, 'effective_weight' => 1.1,
        ]);

        $this->postJson('/api/v1/webhooks/payments', ['prediction_id' => $prediction->id])->assertOk();
        $this->assertSame('active', $prediction->fresh()->payment_status);
        $this->assertNotNull($prediction->fresh()->paid_at);
    }
}
