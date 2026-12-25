<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Fixture;
use App\Services\SafeWellKnownClient;
use Illuminate\Http\Request;

class FixtureController extends Controller
{
    public function index(Request $request, SafeWellKnownClient $urlClient)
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
            ->get()
            ->map(fn (Fixture $fixture) => $this->sanitizeCrests($fixture, $urlClient));

        return response()->json(['fixtures' => $fixtures]);
    }

    public function show(Fixture $fixture, SafeWellKnownClient $urlClient)
    {
        $fixture->loadCount('predictions');

        return response()->json(['fixture' => $this->sanitizeCrests($fixture, $urlClient)]);
    }

    private function sanitizeCrests(Fixture $fixture, SafeWellKnownClient $urlClient): Fixture
    {
        if (is_string($fixture->home_logo_url) && $fixture->home_logo_url !== '') {
            if ($urlClient->validateHttpsMediaUrl($fixture->home_logo_url) !== null) {
                $fixture->setAttribute('home_logo_url', null);
            }
        }
        if (is_string($fixture->away_logo_url) && $fixture->away_logo_url !== '') {
            if ($urlClient->validateHttpsMediaUrl($fixture->away_logo_url) !== null) {
                $fixture->setAttribute('away_logo_url', null);
            }
        }

        return $fixture;
    }
}
