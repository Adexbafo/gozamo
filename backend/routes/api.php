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
})->middleware('auth:sanctum');

Route::prefix('v1')->group(function () {
    Route::post('/auth/challenge', [AuthController::class, 'challenge']);
    Route::post('/auth/verify', [AuthController::class, 'verify']);
    Route::get('/me', [AuthController::class, 'me'])->middleware('auth:sanctum');

    Route::get('/fixtures', [FixtureController::class, 'index']);
    Route::get('/fixtures/{fixture}', [FixtureController::class, 'show']);
    Route::post('/fixtures/{fixture}/predictions', [PredictionController::class, 'store'])->middleware('auth:sanctum');
    Route::get('/predictions/{prediction}', [PredictionController::class, 'show'])->middleware('auth:sanctum');
    Route::post('/webhooks/payments', [PredictionController::class, 'webhook']);

    Route::get('/claims', [ClaimController::class, 'index'])->middleware('auth:sanctum');
    Route::post('/claims/{prediction}/withdraw', [ClaimController::class, 'withdraw'])->middleware('auth:sanctum');

    Route::get('/clubs', [ClubController::class, 'index']);
    Route::post('/clubs/{club}/join', [ClubController::class, 'join'])->middleware('auth:sanctum');
    Route::delete('/clubs/{club}/leave', [ClubController::class, 'leave'])->middleware('auth:sanctum');
    Route::get('/clubs/{club}/messages', [ClubController::class, 'messages']);
    Route::post('/clubs/{club}/messages', [ClubController::class, 'storeMessage'])->middleware('auth:sanctum');
});
