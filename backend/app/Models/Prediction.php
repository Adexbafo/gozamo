<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Prediction extends Model
{
    protected $fillable = [
        'user_id', 'fixture_id', 'side', 'rail', 'stake_sats', 'fee_bps', 'fee_sats',
        'net_pool_sats', 'match_weight', 'early_bonus_pct', 'effective_weight',
        'payment_status', 'claim_status', 'payment_request', 'payout_sats',
        'payout_destination', 'payout_reference', 'settlement_metadata',
        'paid_at', 'settled_at', 'claimed_at',
    ];

    protected function casts(): array
    {
        return [
            'match_weight' => 'float',
            'effective_weight' => 'float',
            'settlement_metadata' => 'array',
            'paid_at' => 'datetime',
            'settled_at' => 'datetime',
            'claimed_at' => 'datetime',
        ];
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }

    public function fixture()
    {
        return $this->belongsTo(Fixture::class);
    }
    //
}
