# Kantin POS

Teaching project: a school canteen point-of-sale. A Flutter app (`mobile/`) talks to a Laravel 12 JSON API (`backend/`) backed by MySQL.

## Backend setup (Windows + XAMPP, Git Bash)

**Use XAMPP's PHP, not the PHP on your PATH.** The `php` on your PATH may be a different version without the `openssl` extension, and Composer will fail on it. Every command below spells out the full XAMPP path on purpose: never replace it with bare `php`. The paths assume XAMPP is installed in its default location, `C:/xampp`; if you installed it elsewhere, adjust them.

1. Start **Apache** and **MySQL** in the XAMPP Control Panel.
2. Create two databases (`ecomm_test` is used only by the automated tests):
   ```bash
   "C:/xampp/mysql/bin/mysql.exe" -u root -e "CREATE DATABASE ecomm; CREATE DATABASE ecomm_test;"
   ```

Semua perintah dari langkah 3 ke bawah dijalankan dari dalam folder `backend/`. Kalau kamu buka terminal baru, `cd` ke sana dulu.

3. Download Composer into `backend/` and install dependencies. This runs Composer under XAMPP's PHP, so it needs no global install and cannot pick the wrong PHP. (If you already have a working `composer` on your PATH that runs on a PHP with openssl, you can use `composer install` instead.)
   ```bash
   cd backend
   curl -sS https://getcomposer.org/installer -o composer-setup.php
   "C:/xampp/php/php.exe" composer-setup.php
   rm composer-setup.php
   "C:/xampp/php/php.exe" composer.phar install
   ```
4. Configure the environment (defaults in `.env.example` match XAMPP: user root, no password, database `ecomm`):
   ```bash
   cp .env.example .env
   "C:/xampp/php/php.exe" artisan key:generate
   ```
5. Sanctum (API tokens) is already part of the project, so `artisan install:api` is **not** needed on a fresh clone.
6. Create the tables and sample data:
   ```bash
   "C:/xampp/php/php.exe" artisan migrate
   "C:/xampp/php/php.exe" artisan db:seed
   ```
7. Start the API (serves on http://127.0.0.1:8000):
   ```bash
   "C:/xampp/php/php.exe" artisan serve
   ```

## Tests

```bash
"C:/xampp/php/php.exe" artisan test
```

Tests run against the MySQL database `ecomm_test` (see `backend/phpunit.xml`), not SQLite, so column types and timezone behaviour match the real app.

The app timezone is `Asia/Jakarta` (`APP_TIMEZONE` in `.env`); daily sales totals depend on it. Laravel 12 ships `config/app.php` with the timezone hardcoded as `'UTC'`; this project changed it to read `APP_TIMEZONE`, so keep that edit if you republish config or upgrade Laravel.

## Akun kasir dan data contoh

`artisan db:seed` mengisi satu akun kasir, 22 menu (12 makanan, 10 minuman) dan beberapa transaksi contoh.

| Username | Password |
|---|---|
| `kasir` | `kasir123` |

This is a shared local teaching account. It is not for production.

The sample transactions are dated relative to the day you seed (today, yesterday, 2 and 3 days ago), so the history screen's default "today" view is never empty. They are all `paid` with `paid_at` set. They deliberately do **not** reduce menu stock: the stock numbers in the seeder are already the current stock, so this is not a bug.

To reset everything to this seeded state: `"C:/xampp/php/php.exe" artisan migrate:fresh --seed` (from `backend/`).

## After pulling: run `migrate:fresh --seed`

Whenever you pull new commits, run this from `backend/`:

```bash
"C:/xampp/php/php.exe" artisan migrate:fresh --seed
```

Several migrations were amended in place during development instead of being added as new ones. A database created from an older checkout silently lacks the unique index on `transaction_items (transaction_id, menu_item_id)`, and plain `artisan migrate` reports "Nothing to migrate" because those migrations are already recorded as run. `migrate:fresh --seed` drops every table and rebuilds it, so it is the only safe way to catch up. It also resets stock and the sample transactions to their seeded values.

## API reference

Base URL: `http://127.0.0.1:8000/api`. Send `Accept: application/json` and, for POST bodies, `Content-Type: application/json`. Money is an unsigned integer in rupiah. Every example below was captured with `curl` against a running `artisan serve` and the freshly seeded database (cashier `kasir` / `kasir123`; tokens are shortened here).

| Method | Path | Token | Purpose |
|---|---|---|---|
| POST | `/login` | no | Exchange username and password for a token |
| POST | `/logout` | yes | Revoke the current token |
| GET | `/menu-items` | yes | The catalogue with current stock |
| POST | `/transactions` | yes | Create a pending transaction (stock untouched) |
| POST | `/transactions/{id}/complete` | yes | Pay it and deduct stock |
| POST | `/transactions/{id}/cancel` | yes | Cancel it (status `failed`), stock untouched |
| GET | `/transactions?date=YYYY-MM-DD` | yes | Paid transactions of one day plus totals |

"Token: yes" means the request must carry `Authorization: Bearer <token>`. Without a valid token the answer is `401 {"message":"Unauthenticated."}`.

A transaction's `status` is `pending`, `paid` or `failed` (cancelled). Only `paid` transactions count towards history and income.

### POST /login

No token. Body: `username`, `password`. Throttled to 5 attempts per minute.

```bash
curl -X POST http://127.0.0.1:8000/api/login \
  -H "Accept: application/json" -H "Content-Type: application/json" \
  -d '{"username":"kasir","password":"kasir123"}'
```

```json
// 200 OK
{"token":"1|dC9jD07EesJ7BR2zdhpXcJheFroqSmYz...","user":{"id":1,"name":"Kasir Kantin","username":"kasir"}}
```

Keep the whole `token` string (including the `1|` prefix) and send it as `Authorization: Bearer <token>` on every other call.

A wrong username or password gives a 422 whose message is Indonesian and sits under `errors.username`, so the login form can show it beneath the field:

```json
// 422 Unprocessable Content
{"message":"Username atau password salah.","errors":{"username":["Username atau password salah."]}}
```

Login is limited to **5 attempts per minute**. The sixth attempt within the minute is refused (the `Retry-After` header says how many seconds to wait; 48 in the capture):

```json
// 429 Too Many Requests
{"message":"Too Many Attempts.", ...}
```

With `APP_DEBUG=true` (the `.env.example` default) Laravel also adds `exception`, `file`, `line` and `trace` fields to error bodies like this one; ignore them, and note the `message` here is English.

### POST /logout

Token required, no body. Revokes the token used for the call.

```bash
curl -X POST http://127.0.0.1:8000/api/logout \
  -H "Accept: application/json" -H "Authorization: Bearer <token>"
```

```
// 204 No Content (empty body)
```

Reusing that token afterwards fails:

```bash
curl http://127.0.0.1:8000/api/menu-items \
  -H "Accept: application/json" -H "Authorization: Bearer <token>"
```

```json
// 401 Unauthorized
{"message":"Unauthenticated."}
```

### GET /menu-items

Token required. Returns all 22 items; `category` is `food` or `drink`. The list is shortened here.

```bash
curl http://127.0.0.1:8000/api/menu-items \
  -H "Accept: application/json" -H "Authorization: Bearer <token>"
```

```json
// 200 OK
{"data":[
  {"id":1,"name":"Nasi Goreng","category":"food","price":10000,"stock":15},
  {"id":2,"name":"Nasi Ayam Geprek","category":"food","price":13000,"stock":12},
  {"id":3,"name":"Mie Ayam","category":"food","price":12000,"stock":10},
  ...
]}
```

### POST /transactions

Token required. Body: `items`, a non-empty list of `{menu_item_id, quantity}` (quantity is an integer of at least 1). The server reads prices from the database and computes the total itself. The transaction is created as `pending`; stock is checked but **not** deducted until you complete it.

```bash
curl -X POST http://127.0.0.1:8000/api/transactions \
  -H "Accept: application/json" -H "Content-Type: application/json" \
  -H "Authorization: Bearer <token>" \
  -d '{"items":[{"menu_item_id":1,"quantity":2},{"menu_item_id":13,"quantity":1}]}'
```

```json
// 201 Created
{"data":{"id":8,"status":"pending","total":23000,"items":[
  {"menu_item_id":1,"name":"Nasi Goreng","quantity":2,"price":10000,"subtotal":20000},
  {"menu_item_id":13,"name":"Es Teh Manis","quantity":1,"price":3000,"subtotal":3000}
]}}
```

Asking for more than is in stock is rejected with 422 and nothing is created (sent with `{"items":[{"menu_item_id":1,"quantity":999}]}`; captured after the order above had been completed, hence "sisa 13" rather than the 15 shown in the menu example):

```json
// 422 Unprocessable Content
{"message":"Stok Nasi Goreng tidak cukup: diminta 999, sisa 13.","errors":{"items":["Stok Nasi Goreng tidak cukup: diminta 999, sisa 13."]}}
```

### POST /transactions/{id}/complete

Token required, no body. Marks a pending transaction `paid` and deducts stock for every line. In the captured session Nasi Goreng went from `stock` 15 to 13 after completing the order above (2 sold), and Es Teh Manis from 40 to 39.

```bash
curl -X POST http://127.0.0.1:8000/api/transactions/8/complete \
  -H "Accept: application/json" -H "Authorization: Bearer <token>"
```

```json
// 200 OK
{"data":{"id":8,"status":"paid","total":23000,"items":[
  {"menu_item_id":1,"name":"Nasi Goreng","quantity":2,"price":10000,"subtotal":20000},
  {"menu_item_id":13,"name":"Es Teh Manis","quantity":1,"price":3000,"subtotal":3000}
]}}
```

Completing a transaction that is already paid is a 409 conflict, and stock is not deducted a second time:

```json
// 409 Conflict
{"message":"Transaksi ini sudah selesai dibayar."}
```

If stock has dropped since the order was created, the re-check at completion fails with a 409 that names every short item and its real stock, so the app can show a readable dialog. Nothing is changed: no stock is deducted and the transaction stays `pending`. This body is taken from the test suite (`CompleteTransactionTest`), not from a live capture:

```json
// 409 Conflict
{"message":"Stok tidak cukup untuk Nasi Goreng dan Es Teh Manis. Pembayaran belum bisa diselesaikan.",
 "items":[
  {"name":"Nasi Goreng","requested":2,"available":1},
  {"name":"Es Teh Manis","requested":3,"available":0}
]}
```

### POST /transactions/{id}/cancel

Token required, no body. Marks a pending transaction `failed`. Stock was never deducted for a pending transaction, so cancelling leaves stock exactly as it was (verified: Nasi Goreng stayed at 13). A cancelled transaction does not appear in history.

Cancelling a transaction that is not pending is a 409 and changes nothing. The message depends on its state (taken from `CancelTransactionTest`, not a live capture): `{"message":"Transaksi ini sudah selesai dibayar."}` if it is already paid, `{"message":"Transaksi ini sudah dibatalkan."}` if it is already cancelled.

```bash
curl -X POST http://127.0.0.1:8000/api/transactions/9/cancel \
  -H "Accept: application/json" -H "Authorization: Bearer <token>"
```

```json
// 200 OK
{"data":{"id":9,"status":"failed","total":10000,"items":[
  {"menu_item_id":1,"name":"Nasi Goreng","quantity":1,"price":10000,"subtotal":10000}
]}}
```

### GET /transactions?date=YYYY-MM-DD

Token required. Returns the **paid** transactions whose payment time falls on that local (Asia/Jakarta) day, newest first, with `total_income` (sum of their totals) and `transaction_count`. Pending and cancelled transactions are left out. The list is shortened here. Transaction objects in every response (create, complete, cancel and history) carry `id`, `status`, `total`, `items` and `paid_at`. `paid_at` is an ISO 8601 timestamp, and `null` until the sale is completed (so always `null` for pending and cancelled transactions). The examples above and below were captured before this field existed and do not show it.

```bash
curl "http://127.0.0.1:8000/api/transactions?date=2026-11-14" \
  -H "Accept: application/json" -H "Authorization: Bearer <token>"
```

```json
// 200 OK
{"data":{"date":"2026-11-14","total_income":92000,"transaction_count":4,"transactions":[
  {"id":8,"status":"paid","total":23000,"items":[
    {"menu_item_id":1,"name":"Nasi Goreng","quantity":2,"price":10000,"subtotal":20000},
    {"menu_item_id":13,"name":"Es Teh Manis","quantity":1,"price":3000,"subtotal":3000}
  ]},
  {"id":3,"status":"paid","total":28000,"items":[ ... ]},
  ...
]}}
```

That day held the 3 seeded transactions (69,000) before the order above was completed; afterwards 4 and 92,000. The order that was created and then cancelled (id 9) is not in the list, and the totals did not change.

### Reading validation errors (for the Flutter client)

Validation failures return 422 with both a top-level `message` and an `errors` object keyed by field. **Read `errors.<field>`, not the top-level `message`.** When several fields fail, Laravel builds `message` from the first error and appends an English suffix. Real example, from `{"items":[{"menu_item_id":999,"quantity":0}]}`:

```json
// 422 Unprocessable Content
{"message":"Menu tidak ditemukan. (and 1 more error)",
 "errors":{"items.0.menu_item_id":["Menu tidak ditemukan."],"items.0.quantity":["Jumlah minimal 1."]}}
```

The `errors` entries are fully Indonesian and safe to show to a cashier; the `(and 1 more error)` suffix is English. The same applies to the empty-cart case (`errors.items`) and to the over-stock error shown above. The 401 body (`Unauthenticated.`) is also English, so the app should handle a 401 by returning to the login screen rather than displaying that text.

## Seeing the sold-out state ("Habis")

Every one of the 22 seeded items has stock above zero, so the catalogue's greyed-out "Habis" state is not visible out of the box. To reach it, either:

- sell an item out through the API: create and complete transactions until its `stock` hits 0 (for example Soto Ayam, id 5, starts at 8), or
- set one item's stock to 0 directly:
  ```bash
  "C:/xampp/mysql/bin/mysql.exe" -u root ecomm -e "UPDATE menu_items SET stock = 0 WHERE id = 5;"
  ```

Run `migrate:fresh --seed` to restore the original stock.
