<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class TransactionResource extends JsonResource
{
    /**
     * Expects the transaction to be loaded with "items.menuItem", so the
     * response carries each item's name and the app can draw a receipt
     * without another request.
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'status' => $this->status,
            'total' => $this->total,
            'paid_at' => $this->paid_at?->toIso8601String(), // null until the sale is completed
            'items' => $this->items->map(fn ($item) => [
                'menu_item_id' => $item->menu_item_id,
                'name' => $item->menuItem->name,
                'quantity' => $item->quantity,
                'price' => $item->price,
                'subtotal' => $item->subtotal,
            ]),
        ];
    }
}
