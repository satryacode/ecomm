<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class TransactionSummaryResource extends JsonResource
{
    /**
     * The history screen: one day's income, the number of sales, and the sales
     * themselves. Built from an array with the keys date, total_income and
     * transactions (a collection of Transaction loaded with "items.menuItem").
     */
    public function toArray(Request $request): array
    {
        return [
            'date' => $this['date'],
            'total_income' => $this['total_income'],
            'transaction_count' => $this['transactions']->count(),
            'transactions' => TransactionResource::collection($this['transactions']),
        ];
    }
}
