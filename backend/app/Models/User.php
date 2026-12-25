<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

#[Hidden(['remember_token'])]
class User extends Authenticatable
{
    use HasApiTokens, HasFactory, Notifiable;

    /**
     * Strictly zero-custody: never store nsec, seed phrases, mnemonics, or NWC URIs.
     */
    protected $fillable = [
        'pubkey',
        'npub',
        'name',
        'display_name',
        'about',
        'avatar_url',
        'nip05',
        'nip05_status',
        'nip05_verified_at',
        'lud16',
    ];

    protected function casts(): array
    {
        return [
            'nip05_verified_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function predictions()
    {
        return $this->hasMany(Prediction::class);
    }

    public function clubs()
    {
        return $this->belongsToMany(Club::class, 'club_members')->withTimestamps();
    }

    public function clubMessages()
    {
        return $this->hasMany(ClubMessage::class);
    }
}
