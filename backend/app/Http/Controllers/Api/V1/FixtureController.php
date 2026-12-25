<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Fixture;
use Illuminate\Http\Request;

class FixtureController extends Controller
{
    public function index(Request $request)
    {
        $request->validate([
            'status' => ['nullable', 'in:upcoming,live,settled'],
            'search' => ['nullable', 'string', 'max:100'],
        ]);
        $fixtures = Fixture::query()
            ->when($request->filled('status'), fn ($query) => $query->where('status', $request->input('status')))
            ->when($request->filled('search'), function ($query) use ($request) {
                $escaped = addcslashes((string) $request->input('search'), '\\%_');
                $query->where(function ($query) use ($escaped) {
                    $query->where('league', 'like', '%'.$escaped.'%')
                        ->orWhere('home_team', 'like', '%'.$escaped.'%')
                        ->orWhere('away_team', 'like', '%'.$escaped.'%');
                });
            })
            ->orderBy('kickoff_at')
            ->get();

        return response()->json(['fixtures' => $fixtures]);
    }

    public function show(Fixture $fixture)
    {
        return response()->json(['fixture' => $fixture->loadCount('predictions')]);
    }
}
