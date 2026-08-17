<?php

use App\Http\Controllers\Api\AdminController;
use App\Http\Controllers\Api\AlertController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\ExpeditionController;
use App\Http\Controllers\Api\GroupController;
use App\Http\Controllers\Api\MountainController;
use App\Http\Controllers\Api\SyncController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::post('auth/register', [AuthController::class, 'register']);
    Route::post('auth/login', [AuthController::class, 'login']);

    Route::get('mountains', [MountainController::class, 'index']);

    Route::middleware(['auth:sanctum'])->group(function () {
        Route::get('auth/me', [AuthController::class, 'me']);
        Route::put('auth/me', [AuthController::class, 'update']);
        Route::post('auth/logout', [AuthController::class, 'logout']);

        Route::get('expeditions/{expedition}', [ExpeditionController::class, 'show']);
        Route::post('expeditions', [ExpeditionController::class, 'store']);
        Route::post('expeditions/{expedition}/start', [ExpeditionController::class, 'start']);
        Route::post('expeditions/checkout', [ExpeditionController::class, 'checkout']);

        Route::post('groups', [GroupController::class, 'store']);
        Route::get('groups', [GroupController::class, 'index']);
        Route::post('groups/join', [GroupController::class, 'join']);
        Route::get('groups/{group}', [GroupController::class, 'show']);
        Route::post('groups/{group}/session/start', [GroupController::class, 'startSession']);
        Route::post('groups/{group}/session/finish', [GroupController::class, 'finishSession']);
        Route::post('groups/{group}/locations', [GroupController::class, 'updateLocation']);
        Route::delete('groups/{group}/leave', [GroupController::class, 'leave']);
        Route::post('groups/{group}/sos', [GroupController::class, 'sos']);
        Route::get('groups/{group}/sos', [GroupController::class, 'sosList']);

        Route::apiResource('emergency-contacts', \App\Http\Controllers\Api\EmergencyContactController::class);
        Route::get('hiking-sessions', [\App\Http\Controllers\Api\HikingSessionController::class, 'index']);
        Route::get('hiking-sessions/{hikingSession}', [\App\Http\Controllers\Api\HikingSessionController::class, 'show']);
        Route::post('hiking-sessions/{hikingSession}/sos', [\App\Http\Controllers\Api\HikingSessionController::class, 'sos']);
        Route::post('sync', [\App\Http\Controllers\Api\MobileSyncController::class, 'sync']);

        Route::post('sync/locations', [SyncController::class, 'locations']);
        Route::post('sync/contacts', [SyncController::class, 'contacts']);

        Route::post('alerts/missing', [AlertController::class, 'store']);

        Route::middleware('role:admin')->prefix('admin')->group(function () {
            Route::get('dashboard', [AdminController::class, 'dashboard']);
            Route::get('expeditions', [AdminController::class, 'expeditions']);
            Route::get('checkouts', [AdminController::class, 'checkouts']);
            Route::get('alerts', [AlertController::class, 'index']);
            Route::patch('alerts/{alert}/resolve', [AlertController::class, 'resolve']);
        });
    });
});
