<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreTransactionRequest;
use App\Http\Resources\TransactionResource;
use App\Http\Resources\TransactionSummaryResource;
use App\Models\MenuItem;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use RuntimeException;

class TransactionController extends Controller
{
    /**
     * GET /api/transactions?date=YYYY-MM-DD (needs a token)
     *
     * The history screen at closing time: the day's total income and how many
     * sales there were. Only "paid" transactions are listed AND counted, so the
     * summary can never disagree with the list under it. A day with no sales is
     * a valid answer (zeros and an empty list), not a 404.
     */
    public function index(Request $request): TransactionSummaryResource
    {
        $request->validate(
            ['date' => 'nullable|date_format:Y-m-d'],
            ['date.date_format' => 'Tanggal harus berformat TTTT-BB-HH, contoh 2026-11-12.'],
        );

        // No date given: today in the app's timezone (Asia/Jakarta).
        $date = $request->query('date') ?: now()->format('Y-m-d');

        // with() loads the items and their menu items once for the whole list,
        // instead of running two extra queries per transaction.
        $transactions = Transaction::paidOn($date)
            ->with('items.menuItem')
            ->latest('paid_at') // newest sale first, as in the approved riwayat design
            ->orderByDesc('id') // tie-break: two sales can share a paid_at second
            ->get();

        return new TransactionSummaryResource([
            'date' => $date,
            'total_income' => (int) $transactions->sum('total'),
            'transactions' => $transactions,
        ]);
    }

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
        $lines = [];
        $total = 0;
        foreach ($quantities as $id => $quantity) {
            $price = $menuItems[$id]->price;
            $subtotal = $price * $quantity;

            $lines[] = [
                'menu_item_id' => $id,
                'quantity' => $quantity,
                'price' => $price,
                'subtotal' => $subtotal,
            ];
            $total += $subtotal;
        }

        // DB::transaction makes the header and all its lines succeed or fail together.
        $transaction = DB::transaction(function () use ($lines, $total) {
            $transaction = Transaction::create(['total' => $total]);

            foreach ($lines as $line) {
                $transaction->items()->create($line);
            }

            return $transaction;
        });

        $transaction->load('items.menuItem');

        return (new TransactionResource($transaction))
            ->response()
            ->setStatusCode(201);
    }

    /**
     * POST /api/transactions/{transaction}/complete (needs a token)
     *
     * The cashier watched the student pay and pressed Selesai. There is no
     * payment gateway, so this press is the only proof of payment. It turns
     * "pending" into "paid" and takes the stock down.
     */
    public function complete(Transaction $transaction): JsonResponse
    {
        // Step 1: only a pending transaction can be completed. This also stops a
        // double tap on Selesai from taking the stock down twice. This reads a
        // possibly stale copy; the locked re-read in Step 2 is the one that counts.
        if ($transaction->status !== Transaction::STATUS_PENDING) {
            return $this->notPendingResponse($transaction);
        }

        // Step 2: the check that must hold. The stock check in store() was only
        // advisory: stock may have changed since the QR code was shown. So we
        // check again, inside a database transaction, with the rows locked. While
        // we hold the lock nobody else can change these rows, so the numbers we
        // read are the numbers we decrement.
        //
        // The closure returns one of three things, and Step 3 reacts to each:
        //   a Transaction  -> it was no longer pending, answer 409 "not pending"
        //   a list of items -> stock is short, answer 409 naming those items
        //   null           -> everything worked, answer 200
        $result = DB::transaction(function () use ($transaction) {
            // Lock the transaction row and re-read its status. Two requests can
            // both pass Step 1; the second one waits here, then sees "paid".
            $locked = Transaction::lockForUpdate()->findOrFail($transaction->id);
            if ($locked->status !== Transaction::STATUS_PENDING) {
                return $locked; // Step 3 answers 409 "not pending"
            }

            // Total quantity per menu item. Summing (instead of trusting one row
            // per item) keeps this check correct even if a transaction ever holds
            // two lines for the same item; the database also forbids that.
            $quantities = $locked->items()->get()
                ->groupBy('menu_item_id')
                ->map->sum('quantity');

            // Lock the menu items in id order so two requests cannot wait on
            // each other in a circle (a deadlock).
            $menuItems = MenuItem::whereIn('id', $quantities->keys())
                ->orderBy('id')
                ->lockForUpdate()
                ->get();

            // Should never happen: menu items cannot be deleted while a line points
            // at them. If one were missing, its stock would silently go untaken, so
            // fail loudly and roll everything back instead.
            if ($menuItems->count() !== $quantities->count()) {
                throw new RuntimeException("A menu item is missing for transaction {$locked->id}.");
            }

            // Check EVERY item before changing anything, so the cashier hears
            // about all the problems at once.
            $problems = [];
            foreach ($menuItems as $menuItem) {
                $requested = $quantities[$menuItem->id];
                if ($requested > $menuItem->stock) {
                    $problems[] = [
                        'name' => $menuItem->name,
                        'requested' => $requested,
                        'available' => $menuItem->stock,
                    ];
                }
            }
            if ($problems) {
                return $problems; // nothing was written; Step 3 answers 409 with this list
            }

            // All items are available: take the stock down. The "stock >= qty"
            // condition makes each UPDATE refuse to go below zero even if
            // something above is wrong. Zero rows changed means it refused;
            // throwing rolls back every decrement made so far. This should never
            // happen while we hold the lock; it is a safety net.
            foreach ($menuItems as $menuItem) {
                $requested = $quantities[$menuItem->id];
                $changed = MenuItem::where('id', $menuItem->id)
                    ->where('stock', '>=', $requested)
                    ->decrement('stock', $requested);
                if ($changed !== 1) {
                    throw new RuntimeException("Stock update refused for menu item {$menuItem->id}.");
                }
            }

            $locked->update([
                'status' => Transaction::STATUS_PAID,
                'paid_at' => now(),
            ]);

            return null; // success; Step 3 answers 200
        });

        // Step 3: report what happened. Nothing is partly done: either every
        // item was decremented and the transaction is paid, or nothing changed.
        if ($result instanceof Transaction) {
            return $this->notPendingResponse($result);
        }

        if ($result) {
            return response()->json([
                'message' => 'Stok tidak cukup untuk '.Arr::join(array_column($result, 'name'), ', ', ' dan ').'. Pembayaran belum bisa diselesaikan.',
                'items' => $result,
            ], 409);
        }

        $transaction->refresh()->load('items.menuItem');

        return (new TransactionResource($transaction))->response();
    }

    /**
     * POST /api/transactions/{transaction}/cancel (needs a token)
     *
     * The student did not pay and the cashier pressed Batal. The transaction is
     * marked "failed" and KEPT, never deleted: the owner wants the trace, for
     * example to track down a discrepancy in the day's cash. Stock never moved
     * (it only moves in complete()), so there is nothing to give back. paid_at
     * stays empty because no payment happened.
     */
    public function cancel(Transaction $transaction): JsonResponse
    {
        // Only a pending transaction can be cancelled. This stops the cashier from
        // un-selling a paid sale, and a double tap on Batal. It is the friendly,
        // readable answer, but it reads a copy that may already be stale.
        if ($transaction->status !== Transaction::STATUS_PENDING) {
            return $this->notPendingResponse($transaction);
        }

        // This is the check that cannot be raced. Selesai and Batal sit side by
        // side, so complete() may commit between the check above and this write.
        // The "status = pending" condition is part of the UPDATE itself, so the
        // database decides in one step. Compare complete(): it writes many rows
        // (stock and status), so it needs a DB::transaction and a locked re-read.
        // This writes one row, so one guarded statement does the whole job and
        // no transaction or lock is needed. Zero rows changed means someone else
        // got there first.
        $changed = Transaction::where('id', $transaction->id)
            ->where('status', Transaction::STATUS_PENDING)
            ->update(['status' => Transaction::STATUS_FAILED]);

        if ($changed === 0) {
            return $this->notPendingResponse($transaction->refresh());
        }

        $transaction->refresh()->load('items.menuItem');

        return (new TransactionResource($transaction))->response();
    }

    /** The 409 for a transaction that is not pending: already paid, or cancelled. */
    private function notPendingResponse(Transaction $transaction): JsonResponse
    {
        $message = $transaction->status === Transaction::STATUS_PAID
            ? 'Transaksi ini sudah selesai dibayar.'
            : 'Transaksi ini sudah dibatalkan.';

        return response()->json(['message' => $message], 409);
    }
}
