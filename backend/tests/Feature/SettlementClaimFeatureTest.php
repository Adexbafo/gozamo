<?php

namespace Tests\Feature;

use App\Models\Fixture;
use App\Models\User;
use App\Services\SettlementService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class SettlementClaimFeatureTest extends TestCase
{
    use RefreshDatabase;

    public function test_settlement_and_claim_prevent_double_claim(): void
    {
        $fixture = Fixture::create([
            'league' => 'Test', 'home_team' => 'Home', 'away_team' => 'Away',
            'home_code' => 'HOM', 'away_code' => 'AWA', 'kickoff_at' => now()->subHour(),
            'status' => 'live', 'min_sats' => 500, 'max_sats' => 5000,
            'fee_bps' => 700, 'base_weight' => 1.0, 'early_bonus_pct' => 10,
        ]);
        $user = User::create(['pubkey' => str_repeat('f', 64)]);
        $winner = $user->predictions()->create([
            'fixture_id' => $fixture->id, 'side' => 'away', 'rail' => 'sats', 'stake_sats' => 1000,
            'fee_bps' => 700, 'fee_sats' => 70, 'net_pool_sats' => 930,
            'match_weight' => 1.0, 'early_bonus_pct' => 10, 'effective_weight' => 1.1,
            'payment_status' => 'active',
        ]);
        $loser = $user->predictions()->create([
            'fixture_id' => $fixture->id, 'side' => 'home', 'rail' => 'sats', 'stake_sats' => 500,
            'fee_bps' => 700, 'fee_sats' => 35, 'net_pool_sats' => 465,
            'match_weight' => 1.0, 'early_bonus_pct' => 10, 'effective_weight' => 1.1,
            'payment_status' => 'active',
        ]);

        app(SettlementService::class)->settle($fixture, 'away');
        $this->assertSame('won', $winner->fresh()->payment_status);
        $this->assertSame('pending_claim', $winner->fresh()->claim_status);
        $this->assertSame('lost', $loser->fresh()->payment_status);
        $this->assertGreaterThan(0, $winner->fresh()->payout_sats);

        Sanctum::actingAs($user, ['*']);
        $this->postJson("/api/v1/claims/{$winner->id}/withdraw", [
            'rail' => 'sats',
            'destination' => 'lnbc100n1mockvalid',
        ])->assertOk()->assertJsonPath('claim_status', 'claimed');

        $this->postJson("/api/v1/claims/{$winner->id}/withdraw", [
            'rail' => 'sats',
            'destination' => 'lnbc100n1mockvalid',
        ])->assertUnprocessable();
    }

    public function test_withdraw_rejects_invalid_monero_destination(): void
    {
        $fixture = Fixture::create([
            'league' => 'Test', 'home_team' => 'Home', 'away_team' => 'Away',
            'home_code' => 'HOM', 'away_code' => 'AWA', 'kickoff_at' => now()->subHour(),
            'status' => 'settled', 'min_sats' => 500, 'max_sats' => 5000,
            'fee_bps' => 700, 'base_weight' => 1.0, 'early_bonus_pct' => 10,
        ]);
        $user = User::create(['pubkey' => str_repeat('1', 64)]);
        $prediction = $user->predictions()->create([
            'fixture_id' => $fixture->id, 'side' => 'home', 'rail' => 'xmr', 'stake_sats' => 1000,
            'fee_bps' => 700, 'fee_sats' => 70, 'net_pool_sats' => 930,
            'match_weight' => 1.0, 'early_bonus_pct' => 10, 'effective_weight' => 1.1,
            'payment_status' => 'won', 'claim_status' => 'pending_claim', 'payout_sats' => 1395,
        ]);
        Sanctum::actingAs($user, ['*']);

        $this->postJson("/api/v1/claims/{$prediction->id}/withdraw", [
            'rail' => 'xmr',
            'destination' => 'invalid',
        ])->assertUnprocessable();
    }

    public function test_withdraw_rejects_empty_malformed_and_unsupported_destination_inputs(): void
    {
        $fixture = Fixture::create([
            'league' => 'Test', 'home_team' => 'Home', 'away_team' => 'Away',
            'home_code' => 'HOM', 'away_code' => 'AWA', 'kickoff_at' => now()->subHour(),
            'status' => 'settled', 'min_sats' => 500, 'max_sats' => 5000,
            'fee_bps' => 700, 'base_weight' => 1.0, 'early_bonus_pct' => 10,
        ]);
        $user = User::create(['pubkey' => str_repeat('2', 64)]);
        $prediction = $user->predictions()->create([
            'fixture_id' => $fixture->id, 'side' => 'home', 'rail' => 'sats', 'stake_sats' => 1000,
            'fee_bps' => 700, 'fee_sats' => 70, 'net_pool_sats' => 930,
            'match_weight' => 1.0, 'early_bonus_pct' => 10, 'effective_weight' => 1.1,
            'payment_status' => 'won', 'claim_status' => 'pending_claim', 'payout_sats' => 1395,
        ]);
        Sanctum::actingAs($user, ['*']);

        $this->postJson("/api/v1/claims/{$prediction->id}/withdraw", [
            'rail' => 'sats',
            'destination' => '',
        ])->assertUnprocessable();

        $this->postJson("/api/v1/claims/{$prediction->id}/withdraw", [
            'rail' => 'sats',
            'destination' => 'not-a-lightning-invoice',
        ])->assertUnprocessable();

        $this->postJson("/api/v1/claims/{$prediction->id}/withdraw", [
            'rail' => 'bitcoin',
            'destination' => 'lnbc100n1mockvalid',
        ])->assertUnprocessable();
    }

    public function test_withdraw_rejects_claim_owned_by_another_user(): void
    {
        $fixture = Fixture::create([
            'league' => 'Test', 'home_team' => 'Home', 'away_team' => 'Away',
            'home_code' => 'HOM', 'away_code' => 'AWA', 'kickoff_at' => now()->subHour(),
            'status' => 'settled', 'min_sats' => 500, 'max_sats' => 5000,
            'fee_bps' => 700, 'base_weight' => 1.0, 'early_bonus_pct' => 10,
        ]);
        $owner = User::create(['pubkey' => str_repeat('3', 64)]);
        $other = User::create(['pubkey' => str_repeat('4', 64)]);
        $prediction = $owner->predictions()->create([
            'fixture_id' => $fixture->id, 'side' => 'home', 'rail' => 'sats', 'stake_sats' => 1000,
            'fee_bps' => 700, 'fee_sats' => 70, 'net_pool_sats' => 930,
            'match_weight' => 1.0, 'early_bonus_pct' => 10, 'effective_weight' => 1.1,
            'payment_status' => 'won', 'claim_status' => 'pending_claim', 'payout_sats' => 1395,
        ]);
        Sanctum::actingAs($other, ['*']);

        $this->postJson("/api/v1/claims/{$prediction->id}/withdraw", [
            'rail' => 'sats',
            'destination' => 'lnbc100n1mockvalid',
        ])->assertNotFound();
    }
}
