<?php

namespace Database\Seeders;

use App\Models\Club;
use App\Models\ClubMessage;
use App\Models\Fixture;
use App\Models\Prediction;
use App\Models\User;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        $user = User::updateOrCreate(
            ['pubkey' => str_repeat('a', 64)],
            ['npub' => 'npub1prototype', 'name' => 'Prototype Player'],
        );

        $fixtures = [
            [
                'league' => 'Premier League', 'home_team' => 'Manchester City', 'away_team' => 'Arsenal',
                'home_code' => 'MCI', 'away_code' => 'ARS', 'kickoff_at' => now()->addHours(3),
                'status' => 'upcoming', 'min_sats' => 500, 'max_sats' => 8000,
                'fee_bps' => 700, 'base_weight' => 1.1200, 'early_bonus_pct' => 12,
                'pool_sats' => 284700,
            ],
            [
                'league' => 'La Liga', 'home_team' => 'Athletic Club', 'away_team' => 'Real Sociedad',
                'home_code' => 'ATH', 'away_code' => 'RSO', 'kickoff_at' => now()->addHours(5),
                'status' => 'upcoming', 'min_sats' => 500, 'max_sats' => 5000,
                'fee_bps' => 600, 'base_weight' => 0.9600, 'early_bonus_pct' => 9,
                'pool_sats' => 115200,
            ],
            [
                'league' => 'Serie A', 'home_team' => 'Napoli', 'away_team' => 'Udinese',
                'home_code' => 'NAP', 'away_code' => 'UDI', 'kickoff_at' => now()->subMinutes(67),
                'status' => 'live', 'home_score' => '2', 'away_score' => '1',
                'min_sats' => 1000, 'max_sats' => 6000, 'fee_bps' => 800,
                'base_weight' => 1.0400, 'early_bonus_pct' => 12, 'pool_sats' => 193400,
            ],
            [
                'league' => 'Bundesliga', 'home_team' => 'Stuttgart', 'away_team' => 'Leverkusen',
                'home_code' => 'VFB', 'away_code' => 'LEV', 'kickoff_at' => now()->subDay(),
                'status' => 'settled', 'home_score' => '1', 'away_score' => '3', 'result_side' => 'away',
                'min_sats' => 1000, 'max_sats' => 7000, 'fee_bps' => 700,
                'base_weight' => 1.0800, 'early_bonus_pct' => 12, 'pool_sats' => 226100,
                'settled_at' => now()->subHours(2),
            ],
            [
                'league' => 'Premier League', 'home_team' => 'Brighton', 'away_team' => 'Brentford',
                'home_code' => 'BHA', 'away_code' => 'BRE', 'kickoff_at' => now()->addDay(),
                'status' => 'upcoming', 'min_sats' => 500, 'max_sats' => 4000,
                'fee_bps' => 500, 'base_weight' => 0.8200, 'early_bonus_pct' => 8,
                'pool_sats' => 68400,
            ],
        ];
        $fixtureModels = [];
        foreach ($fixtures as $fixture) {
            $fixtureModels[$fixture['home_team']] = Fixture::updateOrCreate(
                ['home_team' => $fixture['home_team'], 'away_team' => $fixture['away_team']],
                $fixture,
            );
        }

        $createPrediction = function (Fixture $fixture, array $attributes) use ($user) {
            $stake = (int) ($attributes['stake_sats'] ?? 1000);
            $fee = (int) round($stake * $fixture->fee_bps / 10000);
            Prediction::updateOrCreate(
                ['user_id' => $user->id, 'fixture_id' => $fixture->id, 'side' => $attributes['side'], 'rail' => $attributes['rail']],
                array_merge([
                    'stake_sats' => $stake,
                    'fee_bps' => $fixture->fee_bps,
                    'fee_sats' => $fee,
                    'net_pool_sats' => $stake - $fee,
                    'match_weight' => (float) $fixture->base_weight,
                    'early_bonus_pct' => $fixture->early_bonus_pct,
                    'effective_weight' => round((float) $fixture->base_weight * (1 + $fixture->early_bonus_pct / 100), 4),
                ], $attributes),
            );
        };

        $createPrediction($fixtureModels['Napoli'], [
            'side' => 'home', 'rail' => 'sats', 'stake_sats' => 1800,
            'payment_status' => 'active', 'claim_status' => 'none', 'paid_at' => now(),
        ]);
        $createPrediction($fixtureModels['Brighton'], [
            'side' => 'draw', 'rail' => 'sats', 'stake_sats' => 1200,
            'payment_status' => 'active', 'claim_status' => 'none', 'paid_at' => now(),
        ]);
        $createPrediction($fixtureModels['Stuttgart'], [
            'side' => 'away', 'rail' => 'sats', 'stake_sats' => 2400,
            'payment_status' => 'won', 'claim_status' => 'pending_claim',
            'payout_sats' => 3144, 'paid_at' => now()->subDay(), 'settled_at' => now()->subHours(2),
            'effective_weight' => 1.3100,
            'settlement_metadata' => ['outcome' => 'won', 'message' => 'Weighted payout calculated after the maintenance fee.'],
        ]);
        $createPrediction($fixtureModels['Athletic Club'], [
            'side' => 'home', 'rail' => 'sats', 'stake_sats' => 800,
            'payment_status' => 'lost', 'claim_status' => 'none', 'payout_sats' => 0,
            'settled_at' => now()->subHours(2),
            'settlement_metadata' => ['outcome' => 'lost', 'message' => 'Your prediction did not match the final result.'],
        ]);
        $claimedFixture = $fixtureModels['Stuttgart'];
        Prediction::updateOrCreate([
            'user_id' => $user->id,
            'fixture_id' => $claimedFixture->id,
            'side' => 'away',
            'rail' => 'xmr',
        ], [
            'stake_sats' => 1600,
            'fee_bps' => 700, 'fee_sats' => 112, 'net_pool_sats' => 1488,
            'match_weight' => 1.0800, 'early_bonus_pct' => 12, 'effective_weight' => 1.2096,
            'payment_status' => 'won', 'claim_status' => 'claimed', 'payout_sats' => 2096,
            'payout_destination' => '8'.str_repeat('x', 95),
            'payout_reference' => 'mock-xmr-seed-claimed',
            'paid_at' => now()->subDay(), 'settled_at' => now()->subHours(2), 'claimed_at' => now()->subHour(),
            'settlement_metadata' => ['outcome' => 'won', 'message' => 'XMR weighted payout has been claimed.'],
        ]);

        $clubs = [
            ['name' => 'Manchester Blue', 'short_name' => 'MB', 'accent_color' => 0x65AFFF],
            ['name' => 'North London', 'short_name' => 'NL', 'accent_color' => 0xF5F5F5],
            ['name' => 'Napoli Curva', 'short_name' => 'NC', 'accent_color' => 0x79B9FF],
            ['name' => 'Brighton Seagulls', 'short_name' => 'BS', 'accent_color' => 0x3DDC84],
        ];
        foreach ($clubs as $clubData) {
            $club = Club::updateOrCreate(['name' => $clubData['name']], $clubData);
            $club->members()->syncWithoutDetaching([$user->id]);
        }
        $club = Club::where('name', 'Manchester Blue')->first();
        ClubMessage::updateOrCreate(
            ['club_id' => $club->id, 'body' => 'Pinned prediction: Manchester City vs Arsenal · Club vote: Home 58%'],
            ['user_id' => $user->id, 'pinned' => true],
        );
        ClubMessage::updateOrCreate(
            ['club_id' => $club->id, 'body' => 'City at home is the value pick. Early join weight is worth it.'],
            ['user_id' => $user->id, 'pinned' => false],
        );
    }
}
