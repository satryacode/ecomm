<?php

use App\Http\Controllers\AuthController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

// Public: no token needed, this is how the app gets one.
Route::post('/login', [AuthController::class, 'login']);

// Protected: the request must carry "Authorization: Bearer <token>".
// Add every route that needs a logged-in cashier inside this group.
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);

    Route::get('/user', function (Request $request) {
        return $request->user();
    });
});
