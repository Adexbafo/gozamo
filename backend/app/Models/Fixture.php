<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Fixture extends Model
{
    protected $fillable = [
        'league', 'home_team', 'away_team', 'home_code', 'away_code',
        'home_logo_url', 'away_logo_url', 'kickoff_at',
        'status', 'home_score', 'away_score', 'result_side', 'min_sats', 'max_sats',
        'fee_bps', 'base_weight', 'early_bonus_pct', 'pool_sats', 'pool_xmr', 'pool_breakdown', 'settled_at',
    ];

    protected function casts(): array
    {
        return [
            'kickoff_at' => 'datetime',
            'base_weight' => 'float',
            'pool_xmr' => 'decimal:12',
            'pool_breakdown' => 'array',
            'settled_at' => 'datetime',
        ];
    }

    public function predictions()
    {
        return $this->hasMany(Prediction::class);
    }
    //
}
