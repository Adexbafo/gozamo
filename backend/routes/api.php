<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\ClaimController;
use App\Http\Controllers\Api\V1\ClubController;
use App\Http\Controllers\Api\V1\FixtureController;
use App\Http\Controllers\Api\V1\PredictionController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::get('/user', function (Request $request) {
    return $request->user();
})->middleware('auth.api:gozamo:read');

Route::prefix('v1')->group(function () {
    // Auth
    Route::post('/auth/challenge', [AuthController::class, 'challenge'])->middleware('throttle:auth');
    Route::post('/auth/verify', [AuthController::class, 'verify'])->middleware('throttle:auth');
    Route::get('/me', [AuthController::class, 'me'])->middleware(['auth.api:gozamo:read', 'throttle:60,1']);
    Route::patch('/me', [AuthController::class, 'updateProfile'])->middleware(['auth.api:gozamo:profile', 'throttle:outbound-verify']);
    Route::post('/me/nip05/verify', [AuthController::class, 'verifyNip05'])->middleware(['auth.api:gozamo:profile', 'throttle:outbound-verify']);

    // Fixtures & Pools
    Route::get('/fixtures', [FixtureController::class, 'index'])->middleware('throttle:60,1');
    Route::get('/fixtures/{fixture}', [FixtureController::class, 'show'])->middleware('throttle:60,1');

    // Predictions & Payment Webhook
    Route::post('/fixtures/{fixture}/predictions', [PredictionController::class, 'store'])->middleware(['auth.api:gozamo:predict', 'throttle:predictions']);
    Route::get('/predictions/{prediction}', [PredictionController::class, 'show'])->middleware(['auth.api:gozamo:read', 'throttle:60,1']);
    Route::post('/webhooks/payments', [PredictionController::class, 'webhook'])->middleware('throttle:60,1');

    // Claims & Payout Routing
    Route::get('/claims', [ClaimController::class, 'index'])->middleware(['auth.api:gozamo:read', 'throttle:60,1']);
    Route::get('/claims/payout-route', [ClaimController::class, 'payoutRoute'])->middleware(['auth.api:gozamo:claim', 'throttle:outbound-verify']);
    Route::post('/claims/{prediction}/withdraw', [ClaimController::class, 'withdraw'])->middleware(['auth.api:gozamo:claim', 'throttle:claims']);

    // Supporters Clubs
    Route::get('/clubs', [ClubController::class, 'index'])->middleware('throttle:60,1');
    Route::post('/clubs/{club}/join', [ClubController::class, 'join'])->middleware(['auth.api:gozamo:clubs', 'throttle:clubs']);
    Route::delete('/clubs/{club}/leave', [ClubController::class, 'leave'])->middleware(['auth.api:gozamo:clubs', 'throttle:clubs']);
    Route::get('/clubs/{club}/messages', [ClubController::class, 'messages'])->middleware('throttle:60,1');
    Route::post('/clubs/{club}/messages', [ClubController::class, 'storeMessage'])->middleware(['auth.api:gozamo:clubs', 'throttle:clubs']);
});
