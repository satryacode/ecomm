<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreTransactionRequest;
use App\Http\Resources\TransactionResource;
use App\Models\MenuItem;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class TransactionController extends Controller
{
    /**
     * POST /api/transactions (needs a token)
     *
     * The cashier pressed Bayar. We create a "pending" transaction and the app
     * shows a QR code. Stock does NOT change here; it only changes when the
     * payment is confirmed.
     */
    public function store(StoreTransactionRequest $request): JsonResponse
    {
        // Step 1: merge duplicate lines. Asking for 2 Nasi Goreng and then
        // 2 more is a request for 4, and 4 is what must be checked against stock.
        $quantities = [];
        foreach ($request->validated('items') as $line) {
            $id = $line['menu_item_id'];
            $quantities[$id] = ($quantities[$id] ?? 0) + $line['quantity'];
        }

        $menuItems = MenuItem::whereIn('id', array_keys($quantities))->get()->keyBy('id');

        // Step 2: check stock. This is a business rule, so it lives here in the
        // backend; the app cannot be trusted to enforce it. The message names
        // the item and its real stock so the cashier can tell the student.
        $problems = [];
        foreach ($quantities as $id => $quantity) {
            $menuItem = $menuItems[$id];
            if ($quantity > $menuItem->stock) {
                $problems[] = "Stok {$menuItem->name} tidak cukup: diminta {$quantity}, sisa {$menuItem->stock}.";
            }
        }
        if ($problems) {
            throw ValidationException::withMessages(['items' => $problems]);
        }

        // Step 3: the server computes the money. Prices come from the database
        // and the total is the sum of the line subtotals. Any "price" or "total"
        // in the request body is never read, so the app cannot set its own price.
        // This is the project's headline example of a rule living in the backend.
        //
        // DB::transaction makes the header and all its lines succeed or fail together.
        $transaction = DB::transaction(function () use ($quantities, $menuItems) {
            $transaction = Transaction::create(['total' => 0]);
            $total = 0;

            foreach ($quantities as $id => $quantity) {
                $price = $menuItems[$id]->price;
                $subtotal = $price * $quantity;

                $transaction->items()->create([
                    'menu_item_id' => $id,
                    'quantity' => $quantity,
                    'price' => $price,
                    'subtotal' => $subtotal,
                ]);
                $total += $subtotal;
            }

            $transaction->update(['total' => $total]);

            return $transaction;
        });

        $transaction->load('items.menuItem');

        return (new TransactionResource($transaction))
            ->response()
            ->setStatusCode(201);
    }
}
