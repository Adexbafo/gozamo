<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Club;
use Illuminate\Http\Request;

class ClubController extends Controller
{
    public function index(Request $request)
    {
        $request->validate(['search' => ['nullable', 'string', 'max:100']]);
        $clubs = Club::query()
            ->when($request->filled('search'), fn ($query) => $query->where('name', 'like', '%'.$request->input('search').'%'))
            ->withCount('members')
            ->latest()
            ->get()
            ->map(function (Club $club) use ($request) {
                $club->setAttribute('is_joined', $request->user()
                    ? $club->members()->whereKey($request->user()->id)->exists()
                    : false);

                return $club;
            });

        return response()->json(['clubs' => $clubs]);
    }

    public function join(Request $request, Club $club)
    {
        $club->members()->syncWithoutDetaching([$request->user()->id]);

        return response()->json(['club_id' => $club->id, 'is_joined' => true]);
    }

    public function leave(Request $request, Club $club)
    {
        $club->members()->detach($request->user()->id);

        return response()->json(['club_id' => $club->id, 'is_joined' => false]);
    }

    public function messages(Club $club)
    {
        $messages = $club->messages()->with('user:id,pubkey,npub')->latest()->limit(100)->get();

        return response()->json(['messages' => $messages]);
    }

    public function storeMessage(Request $request, Club $club)
    {
        $data = $request->validate([
            'body' => ['required', 'string', 'max:1000'],
        ]);
        $message = $club->messages()->create([
            'user_id' => $request->user()->id,
            'body' => $data['body'],
            'pinned' => false,
        ]);

        return response()->json(['message' => $message->load('user:id,pubkey,npub')], 201);
    }
}
