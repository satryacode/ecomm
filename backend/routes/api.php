<?php

use App\Http\Controllers\AuthController;
use App\Http\Controllers\MenuItemController;
use App\Http\Controllers\TransactionController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

// Public: no token needed, this is how the app gets one.
// throttle:5,1 allows 5 attempts per minute, so passwords cannot be guessed in a fast loop.
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:5,1');

// Protected: the request must carry "Authorization: Bearer <token>".
// Add every route that needs a logged-in cashier inside this group.
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);

    Route::get('/user', function (Request $request) {
        return $request->user();
    });

    Route::get('/menu-items', [MenuItemController::class, 'index']);
    Route::get('/transactions', [TransactionController::class, 'index']);
    Route::post('/transactions', [TransactionController::class, 'store']);
    Route::post('/transactions/{transaction}/complete', [TransactionController::class, 'complete']);
    Route::post('/transactions/{transaction}/cancel', [TransactionController::class, 'cancel']);
});
