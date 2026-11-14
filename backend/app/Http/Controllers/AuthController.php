<?php

namespace App\Http\Controllers;

use App\Http\Requests\LoginRequest;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    /**
     * POST /api/login
     *
     * The app sends a username and password. If they are right, we answer with
     * a token. The app stores that token and sends it back on every later
     * request in the header "Authorization: Bearer <token>".
     */
    public function login(LoginRequest $request): JsonResponse
    {
        $user = User::where('username', $request->username)->first();

        // Same message for "no such user" and "wrong password", so the
        // response does not reveal which usernames exist.
        if (! $user || ! Hash::check($request->password, $user->password)) {
            // Laravel turns this into a 422 response with an "errors" object.
            // The login form shows errors.username[0] under the username field.
            throw ValidationException::withMessages([
                'username' => 'Username atau password salah.',
            ]);
        }

        return response()->json([
            'token' => $user->createToken('kantin-app')->plainTextToken,
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
            ],
        ]);
    }

    /**
     * POST /api/logout (needs a token)
     *
     * Deletes only the token that made this request, so a cashier who is
     * logged in on a tablet and a browser stays logged in on the other one.
     */
    public function logout(Request $request): Response
    {
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }
}
