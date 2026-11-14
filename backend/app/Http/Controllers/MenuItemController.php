<?php

namespace App\Http\Controllers;

use App\Http\Resources\MenuItemResource;
use App\Models\MenuItem;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class MenuItemController extends Controller
{
    /**
     * GET /api/menu-items (needs a token)
     *
     * The whole catalogue, sold-out items included. The app greys out a card
     * whose stock is 0, so the cashier sees that it is sold out instead of
     * wondering where it went.
     */
    public function index(): AnonymousResourceCollection
    {
        return MenuItemResource::collection(MenuItem::orderBy('id')->get());
    }
}
