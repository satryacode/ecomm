<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MenuItemResource extends JsonResource
{
    /** The fields the app needs to draw one card in the catalogue. */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'category' => $this->category,
            'price' => $this->price,
            'stock' => $this->stock,
            // Host comes from the request so a phone on the LAN gets a reachable URL (never asset()/APP_URL).
            'image_url' => $this->image ? $request->getSchemeAndHttpHost().'/images/menu/'.$this->image : null,
        ];
    }
}
