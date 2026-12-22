<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class ClubMessage extends Model
{
    protected $fillable = ['club_id', 'user_id', 'body', 'pinned'];

    protected function casts(): array
    {
        return ['pinned' => 'boolean'];
    }

    public function club()
    {
        return $this->belongsTo(Club::class);
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }
    //
}
