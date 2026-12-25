<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class IdempotencyKey extends Model
{
    protected $fillable = [
        'user_id',
        'route',
        'idempotency_key',
        'request_hash',
        'status_code',
        'response_body',
        'expires_at',
    ];

    protected function casts(): array
    {
        return [
            'status_code' => 'integer',
            'response_body' => 'array',
            'expires_at' => 'datetime',
        ];
    }
}
