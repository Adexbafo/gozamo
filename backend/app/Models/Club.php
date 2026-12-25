<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Club extends Model
{
    protected $fillable = ['name', 'short_name', 'logo_url', 'accent_color', 'description'];

    public function members()
    {
        return $this->belongsToMany(User::class, 'club_members')->withTimestamps();
    }

    public function messages()
    {
        return $this->hasMany(ClubMessage::class);
    }
    //
}
