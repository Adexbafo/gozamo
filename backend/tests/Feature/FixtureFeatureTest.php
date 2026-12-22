<?php

namespace Tests\Feature;

use App\Models\Fixture;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class FixtureFeatureTest extends TestCase
{
    use RefreshDatabase;

    public function test_fixture_listing_supports_status_and_search_filters(): void
    {
        Fixture::create($this->fixtureAttributes(['status' => 'live', 'league' => 'Premier League', 'home_team' => 'City']));
        Fixture::create($this->fixtureAttributes(['status' => 'settled', 'league' => 'La Liga', 'home_team' => 'Barcelona']));

        $this->getJson('/api/v1/fixtures?status=live&search=City')
            ->assertOk()
            ->assertJsonCount(1, 'fixtures')
            ->assertJsonPath('fixtures.0.status', 'live');
    }

    private function fixtureAttributes(array $overrides = []): array
    {
        return array_merge([
            'league' => 'Test League',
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
            'early_bonus_pct' => 12,
        ], $overrides);
    }
}
