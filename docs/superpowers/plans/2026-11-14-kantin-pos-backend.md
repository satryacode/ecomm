# Kantin POS Backend Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Laravel API and MySQL schema for the school canteen POS, so the Flutter app has a working, tested backend to integrate against.

**Architecture:** Standard unmodified Laravel 12 MVC — `routes/api.php`, controllers, Eloquent models, form requests, API resources, migrations, seeders. Sanctum token auth. Four tables: users, menu_items, transactions, transaction_items. Business rules (stock limits, status transitions) are enforced server-side; the Flutter client's validation is convenience only. Stock moves exactly once, inside a DB transaction, on the `pending → paid` transition.

**Tech Stack:** Laravel 12, PHP 8.2.12 (XAMPP's, at `C:\xampp\php\php.exe`), MariaDB 10.4.32, Laravel Sanctum, PHPUnit feature tests.

**Spec:** `docs/superpowers/specs/2026-11-14-kantin-pos-design.md`

## Global Constraints

- **Teaching project. The spec's anti-goal #1 is complex abstraction.** No interface/abstract class with a single implementation, no DI container wiring, no code generation, no repository or service-layer pattern on top of Eloquent. A student must be able to Ctrl+click from route to controller to model. If a construct cannot be explained in one paragraph, it does not belong here.
- **PHP is XAMPP's, not the one on PATH.** Use `C:\xampp\php\php.exe`. The PATH `php` (8.4.27) has no openssl and Composer cannot run on it.
- **Composer:** `C:\Users\53205\bin\composer.phar`, or `composer` via `C:\Users\53205\bin\composer.bat` in a fresh shell.
- **Database:** existing empty database `ecomm` on `127.0.0.1:3306`, user `root`, empty password.
- **`APP_TIMEZONE=Asia/Jakarta`.** Non-negotiable: the daily summary is acceptance criterion 5 and UTC silently breaks it after 17:00 local.
- **Money is unsigned integer rupiah.** No decimals, no float, no cents.
- **Identifiers and code in English; user-facing strings in Indonesian.**
- **Status values, exact strings:** `pending`, `paid`, `failed`.
- **Category values, exact strings:** `food`, `drink`.
- **22 seeded menu items** exactly as the spec's §7 tables list them (12 food, 10 drink), with those prices and stock numbers.
- **No menu images.** No image column, no storage serving.
- **Stock may never go negative.** No partial fulfilment of a transaction, ever.

## Review Focus

Input classes the spec implies that no task's happy path exercises. Each has its test assigned to the task that owns the code:

1. **Timezone day boundary** — a transaction paid at 23:30 WIB must appear in that local date's summary, not the next day's. UTC storage plus `Asia/Jakarta` app timezone is exactly where this breaks silently. → Task 8.
2. **Double-tap "Selesai"** — completing an already-`paid` transaction must not decrement stock a second time. The cashier is holding a tablet and the network may be slow. → Task 6.
3. **Stock changed underneath a pending transaction** — stock re-check at completion fails: must return an error naming the item and its real stock, leave the status `pending`, and touch no stock. → Task 6.
4. **Malformed cart** — empty items array, quantity 0 or negative, non-integer quantity, unknown `menu_item_id`, duplicate `menu_item_id` in one cart. → Task 5.
5. **Unauthenticated and cross-state access** — every endpoint except login returns 401 without a token; completing or cancelling an already-`failed` transaction returns a 4xx, not a 500. → Tasks 4, 6, 7.

---

## File Structure

```
backend/                                    # Laravel 12 project
  .env                                      # local, gitignored
  .env.example                              # committed, documents XAMPP values
  routes/api.php                            # all 7 endpoints, created by install:api
  app/Models/User.php                       # + HasApiTokens
  app/Models/MenuItem.php                   # fillable, casts, scopes
  app/Models/Transaction.php                # status consts, items(), scopePaidOn()
  app/Models/TransactionItem.php            # belongsTo both
  app/Http/Controllers/AuthController.php          # login, logout
  app/Http/Controllers/MenuItemController.php      # index
  app/Http/Controllers/TransactionController.php   # store, complete, cancel, index
  app/Http/Requests/LoginRequest.php
  app/Http/Requests/StoreTransactionRequest.php
  app/Http/Resources/MenuItemResource.php
  app/Http/Resources/TransactionResource.php       # includes items
  app/Http/Resources/TransactionSummaryResource.php
  database/migrations/*_create_menu_items_table.php
  database/migrations/*_create_transactions_table.php
  database/migrations/*_create_transaction_items_table.php
  database/seeders/DatabaseSeeder.php
  database/seeders/MenuItemSeeder.php              # the 22 items
  database/seeders/CashierSeeder.php               # the one shared account
  database/seeders/SampleTransactionSeeder.php     # relative dates
  tests/Feature/AuthTest.php
  tests/Feature/MenuItemTest.php
  tests/Feature/CreateTransactionTest.php
  tests/Feature/CompleteTransactionTest.php
  tests/Feature/CancelTransactionTest.php
  tests/Feature/TransactionHistoryTest.php
README.md                                   # backend half; FE–BE diagram lands in plan 2
```

Controllers are split by resource, not by verb — four small files, each one thing. Stock mutation lives in `TransactionController::complete` and nowhere else, so a student has exactly one place to read to understand it.

## API contract

All routes prefixed `/api`. All except `POST /login` require `Authorization: Bearer <token>`.

| Method | Path | Purpose |
|---|---|---|
| POST | `/login` | `{username, password}` → `{token, user}` |
| POST | `/logout` | revoke current token → 204 |
| GET | `/menu-items` | list all 22 with stock |
| POST | `/transactions` | create `pending`, no stock change → transaction with items |
| POST | `/transactions/{id}/complete` | re-check stock, decrement, → `paid` |
| POST | `/transactions/{id}/cancel` | → `failed`, no stock change |
| GET | `/transactions?date=YYYY-MM-DD` | summary + `paid`-only list for that local date |

---

### Task 1: Scaffold Laravel, connect MySQL, init repo

**Files:**
- Create: `backend/` (whole Laravel 12 project), `backend/.env`, `backend/.env.example`, `.gitignore`, `README.md`
- Test: `backend/tests/Feature/ExampleTest.php` (shipped with Laravel)

**Interfaces:**
- Consumes: nothing.
- Produces: a booting Laravel 12 app at `backend/`, `routes/api.php` present, Sanctum installed, `php artisan migrate` succeeding against the `ecomm` database.

- [ ] **Step 1: Create the project and install the API scaffolding**

```bash
cd D:/Projects/ecomm
"C:/xampp/php/php.exe" "C:/Users/53205/bin/composer.phar" create-project laravel/laravel backend
cd backend
"C:/xampp/php/php.exe" artisan install:api
```

`install:api` is what creates `routes/api.php` and installs Sanctum on Laravel 11/12 — it is not optional and not already done.

- [ ] **Step 2: Configure `backend/.env`**

Set exactly: `APP_TIMEZONE=Asia/Jakarta`, `DB_CONNECTION=mysql`, `DB_HOST=127.0.0.1`, `DB_PORT=3306`, `DB_DATABASE=ecomm`, `DB_USERNAME=root`, `DB_PASSWORD=` (empty). Mirror all of it into `.env.example` with the same values, since they are the local XAMPP defaults a student needs.

- [ ] **Step 3: Enable CORS so Flutter web can reach the API**

```bash
"C:/xampp/php/php.exe" artisan config:publish cors
```

In `config/cors.php` set `paths` to `['api/*']` and leave origins open for local development. Needed because plan 2 verifies the Flutter app in Chrome.

- [ ] **Step 4: Run the migrations**

Run: `"C:/xampp/php/php.exe" artisan migrate`
Expected: Laravel's default users/cache/jobs tables plus Sanctum's `personal_access_tokens` are created, no connection error.

- [ ] **Step 5: Run the shipped test suite**

Run: `"C:/xampp/php/php.exe" artisan test`
Expected: PASS. This proves the app boots and the test database config works before any of our own code exists.

- [ ] **Step 6: Initialise the repo and write the README setup section**

`git init` at `D:/Projects/ecomm`. `.gitignore` covers `/backend/vendor`, `/backend/.env`, `/mobile/build`, `.superpowers/`, and keeps lockfiles. README documents: start XAMPP Apache+MySQL, create the `ecomm` database, the **XAMPP-PHP-not-PATH-PHP trap**, `composer install`, `.env` copy, `artisan install:api`, `migrate`, `db:seed`, `artisan serve`.

- [ ] **Step 7: Commit**

```bash
git add -A
git commit -m "chore: scaffold Laravel 12 backend with Sanctum and MySQL config"
```

---

### Task 2: Schema and models

**Files:**
- Create: three migrations, `app/Models/MenuItem.php`, `app/Models/Transaction.php`, `app/Models/TransactionItem.php`
- Modify: `app/Models/User.php` (add `HasApiTokens`), `database/migrations/0001_01_01_000000_create_users_table.php` (add `username`)
- Test: `tests/Feature/SchemaTest.php`

**Interfaces:**
- Consumes: Task 1's app.
- Produces:
  - `MenuItem`: `name:string`, `category:enum('food','drink')`, `price:unsignedInteger`, `stock:unsignedInteger`. Scope `scopeAvailable()` → `stock > 0`.
  - `Transaction`: `status:enum('pending','paid','failed')` default `pending`, `total:unsignedInteger`, `paid_at:timestamp nullable`. Consts `STATUS_PENDING`, `STATUS_PAID`, `STATUS_FAILED`. Relation `items(): HasMany`. Scope `scopePaidOn(string $date)`.
  - `TransactionItem`: `transaction_id`, `menu_item_id`, `quantity:unsignedInteger`, `price:unsignedInteger` (copied at purchase time), `subtotal:unsignedInteger`. Relations `transaction(): BelongsTo`, `menuItem(): BelongsTo`.
  - `User`: a `username:string unique` column added to Laravel's shipped users migration, placed after `name`. Login is by username, not email — the cashier account is a shared local login and a username is what the Flutter form shows. `email` stays on the table as Laravel ships it, nullable, unused.

`price` is duplicated onto `transaction_items` on purpose: old receipts must not change when a menu price changes. Note that reason in a one-line comment in the migration — it is one of the things this project teaches.

- [ ] **Step 1: Write the failing test**

`tests/Feature/SchemaTest.php` with: `test_menu_item_can_be_created_with_category_and_stock`, `test_transaction_defaults_to_pending_status`, `test_transaction_has_many_items`, `test_transaction_item_belongs_to_menu_item`, `test_available_scope_excludes_zero_stock`. Assert on the exact status and category strings from Global Constraints.

- [ ] **Step 2: Run to verify it fails**

Run: `"C:/xampp/php/php.exe" artisan test --filter=SchemaTest`
Expected: FAIL — `Class "App\Models\MenuItem" not found`.

- [ ] **Step 3: Write the three migrations and four models**

`transaction_items` carries a foreign key to `transactions` with `cascadeOnDelete`, and to `menu_items` with `restrictOnDelete` (a sold menu item must not be deletable out from under a receipt). Add `HasApiTokens` to `User`.

- [ ] **Step 4: Migrate and run the test**

Run: `"C:/xampp/php/php.exe" artisan migrate` then `artisan test --filter=SchemaTest`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: add menu item, transaction and transaction item schema"
```

---

### Task 3: Seeders

**Files:**
- Create: `database/seeders/MenuItemSeeder.php`, `CashierSeeder.php`, `SampleTransactionSeeder.php`
- Modify: `database/seeders/DatabaseSeeder.php`
- Test: `tests/Feature/SeederTest.php`

**Interfaces:**
- Consumes: Task 2's models.
- Produces: a seeded database — one cashier, 22 menu items, sample paid transactions dated relative to the seed run.

Cashier credentials: username `kasir`, password `kasir123`. Documented in the README; this is a shared local teaching account, which is exactly why it is allowed to be this weak and why the README must say it is not for production.

`SampleTransactionSeeder` dates transactions **relative to the seed run** — today, yesterday, −2, −3 days — so that a student seeding on any day sees a populated default "today" view. Sample transactions do **not** decrement stock: the §7 stock numbers are the current stock. Put that in a comment and in the README so nobody hunts for a bug that isn't there.

- [ ] **Step 1: Write the failing test**

`tests/Feature/SeederTest.php`: `test_seeds_22_menu_items_with_12_food_and_10_drink`, `test_seeds_one_cashier_account`, `test_seeds_paid_transactions_dated_today_and_earlier`, `test_seeded_menu_prices_match_spec` (assert three exact pairs: Nasi Goreng 10000, Es Teh Manis 3000, Jus Alpukat 10000).

- [ ] **Step 2: Run to verify it fails**

Run: `artisan test --filter=SeederTest` → FAIL, seeder classes missing.

- [ ] **Step 3: Implement the three seeders from the spec's §7 tables**

Copy all 22 rows verbatim. Call them in order from `DatabaseSeeder`: cashier, menu items, then sample transactions.

- [ ] **Step 4: Seed for real and run the test**

Run: `artisan migrate:fresh --seed` then `artisan test --filter=SeederTest`
Expected: PASS, and `SELECT COUNT(*) FROM menu_items` is 22.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: seed cashier account, 22 menu items and sample transactions"
```

---

### Task 4: Login and logout

**Files:**
- Create: `app/Http/Controllers/AuthController.php`, `app/Http/Requests/LoginRequest.php`
- Modify: `routes/api.php`
- Test: `tests/Feature/AuthTest.php`

**Interfaces:**
- Consumes: `User` with `HasApiTokens` (Task 2), seeded cashier (Task 3).
- Produces: `POST /api/login` → 200 `{token: string, user: {id, name, username}}`; `POST /api/logout` → 204. All later tasks' tests authenticate with `Sanctum::actingAs($user)`.

The `username` column comes from Task 2.

- [ ] **Step 1: Write the failing test**

`AuthTest.php`: `test_login_with_valid_credentials_returns_token`, `test_login_with_wrong_password_returns_422`, `test_login_with_unknown_username_returns_422`, `test_logout_revokes_the_current_token`, `test_protected_route_without_token_returns_401`.

- [ ] **Step 2: Run to verify it fails**

Run: `artisan test --filter=AuthTest` → FAIL, route not defined.

- [ ] **Step 3: Implement `AuthController::login(LoginRequest $request)` and `::logout(Request $request)`**

`login` validates `username` and `password` required, verifies with `Hash::check`, and on failure throws `ValidationException` so Laravel returns 422 with a readable Indonesian message — not a bare 401, because the Flutter form shows the message under the field. `logout` deletes the current access token. Register both in `routes/api.php`, with `logout` inside `middleware('auth:sanctum')`.

- [ ] **Step 4: Run to verify it passes**

Run: `artisan test --filter=AuthTest` → PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: add Sanctum login and logout endpoints"
```

---

### Task 5: Menu catalog and transaction creation

**Files:**
- Create: `app/Http/Controllers/MenuItemController.php`, `app/Http/Controllers/TransactionController.php`, `app/Http/Requests/StoreTransactionRequest.php`, `app/Http/Resources/MenuItemResource.php`, `app/Http/Resources/TransactionResource.php`
- Modify: `routes/api.php`
- Test: `tests/Feature/MenuItemTest.php`, `tests/Feature/CreateTransactionTest.php`

**Interfaces:**
- Consumes: Task 2's models, Task 4's auth.
- Produces:
  - `GET /api/menu-items` → 200 `{data: [{id, name, category, price, stock}]}`
  - `POST /api/transactions` body `{items: [{menu_item_id, quantity}]}` → 201 `{data: {id, status:"pending", total, items:[{menu_item_id, name, quantity, price, subtotal}]}}`

`store` computes `total` and each `subtotal` **server-side** from the database's current prices, ignoring any amount the client sends. It copies `menu_items.price` into `transaction_items.price`. It validates that every requested quantity is `<= stock` and rejects with 422 naming the item — but **changes no stock**.

- [ ] **Step 1: Write the failing tests**

`MenuItemTest.php`: `test_index_returns_all_seeded_items_with_stock`, `test_index_requires_authentication`.

`CreateTransactionTest.php`: `test_creates_pending_transaction_with_server_computed_total`, `test_does_not_change_stock`, `test_copies_current_price_onto_transaction_item`, `test_rejects_quantity_above_stock_with_422_naming_the_item`, `test_rejects_zero_quantity`, `test_rejects_negative_quantity`, `test_rejects_empty_items_array`, `test_rejects_unknown_menu_item_id`, `test_rejects_out_of_stock_item`, `test_merges_duplicate_menu_item_ids_in_one_cart`, `test_requires_authentication`.

The duplicate-id test pins a decision: two entries for the same menu item are summed and validated against stock as one line, rather than passing two half-checks that together exceed stock.

- [ ] **Step 2: Run to verify they fail**

Run: `artisan test --filter="MenuItemTest|CreateTransactionTest"` → FAIL, routes not defined.

- [ ] **Step 3: Implement both controllers, the form request and the resources**

`StoreTransactionRequest` rules: `items` required array min 1; `items.*.menu_item_id` required integer exists; `items.*.quantity` required integer min 1. Stock sufficiency is checked in the controller (it needs the merged quantities), with Indonesian messages naming the menu item and its real stock.

- [ ] **Step 4: Run to verify they pass**

Run: `artisan test --filter="MenuItemTest|CreateTransactionTest"` → PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: add menu catalog and pending transaction creation"
```

---

### Task 6: Complete a transaction and move stock

**Files:**
- Modify: `app/Http/Controllers/TransactionController.php`, `routes/api.php`
- Test: `tests/Feature/CompleteTransactionTest.php`

**Interfaces:**
- Consumes: Task 5's `store`.
- Produces: `POST /api/transactions/{id}/complete` → 200 with the transaction now `paid` and `paid_at` set; 409 with `{message, items:[{name, requested, available}]}` when the stock re-check fails; 409 when the transaction is not `pending`.

This is the heart of the spec. Inside one `DB::transaction`, with the rows locked (`lockForUpdate`): re-read each menu item, re-verify `quantity <= stock`, decrement stock, set `status = paid` and `paid_at = now()`. If any check fails, roll back entirely — status stays `pending`, no stock moves, and the response names each offending item with its real stock so the cashier's dialog can be specific. No partial fulfilment.

- [ ] **Step 1: Write the failing tests**

`CompleteTransactionTest.php`: `test_completing_sets_status_paid_and_paid_at`, `test_completing_decrements_stock_by_purchased_quantity`, `test_completing_twice_does_not_decrement_stock_again` (second call → 409, stock unchanged), `test_completing_a_failed_transaction_returns_409`, `test_stock_recheck_failure_leaves_status_pending_and_stock_untouched` (set up by creating a pending transaction then lowering the menu item's stock directly), `test_stock_recheck_failure_response_names_item_and_available_stock`, `test_stock_never_goes_negative`, `test_requires_authentication`.

- [ ] **Step 2: Run to verify they fail**

Run: `artisan test --filter=CompleteTransactionTest` → FAIL, route not defined.

- [ ] **Step 3: Implement `TransactionController::complete(Transaction $transaction)`**

Guard the status first: anything other than `pending` → 409. Then the locked re-check-and-decrement inside `DB::transaction`.

- [ ] **Step 4: Run to verify they pass**

Run: `artisan test --filter=CompleteTransactionTest` → PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: complete transaction with locked stock re-check and decrement"
```

---

### Task 7: Cancel a transaction

**Files:**
- Modify: `app/Http/Controllers/TransactionController.php`, `routes/api.php`
- Test: `tests/Feature/CancelTransactionTest.php`

**Interfaces:**
- Consumes: Task 5's `store`.
- Produces: `POST /api/transactions/{id}/cancel` → 200 with status `failed`; 409 when the transaction is not `pending`.

The record is kept, never deleted — the spec is explicit that a failed transaction leaves a trace.

- [ ] **Step 1: Write the failing tests**

`CancelTransactionTest.php`: `test_cancelling_sets_status_failed`, `test_cancelling_does_not_change_stock`, `test_cancelled_transaction_row_is_kept`, `test_cancelling_a_paid_transaction_returns_409`, `test_requires_authentication`.

- [ ] **Step 2: Run to verify they fail**

Run: `artisan test --filter=CancelTransactionTest` → FAIL.

- [ ] **Step 3: Implement `TransactionController::cancel(Transaction $transaction)`**

- [ ] **Step 4: Run to verify they pass** → PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: add transaction cancellation keeping the failed record"
```

---

### Task 8: Daily history and summary

**Files:**
- Modify: `app/Http/Controllers/TransactionController.php`, `routes/api.php`
- Create: `app/Http/Resources/TransactionSummaryResource.php`
- Test: `tests/Feature/TransactionHistoryTest.php`

**Interfaces:**
- Consumes: Tasks 6 and 7.
- Produces: `GET /api/transactions?date=YYYY-MM-DD` → 200 `{data: {date, total_income, transaction_count, transactions: [...]}}`.

`total_income` and `transaction_count` count **only `paid`** transactions, and the list contains only `paid` ones — so the summary can never disagree with the list below it, which is the whole reason the spec chose this layout. `date` defaults to today in `Asia/Jakarta` when the parameter is absent.

- [ ] **Step 1: Write the failing tests**

`TransactionHistoryTest.php`: `test_returns_total_income_and_count_for_the_date`, `test_excludes_failed_transactions_from_list_and_totals`, `test_excludes_pending_transactions_from_list_and_totals`, `test_returns_zeros_for_a_date_with_no_transactions`, `test_defaults_to_today_when_date_is_omitted`, `test_rejects_a_malformed_date_with_422`, `test_includes_transaction_items_in_each_row`, `test_requires_authentication`, and the timezone test:

```php
public function test_transaction_paid_late_at_night_wib_counts_on_that_local_date(): void
{
    // paid_at 2026-11-12 23:30 Asia/Jakarta == 2026-11-12 16:30 UTC
    // must appear under date=2026-11-12, not 2026-11-13
}
```

Assert both: it appears for `2026-11-12` and is absent for `2026-11-13`.

- [ ] **Step 2: Run to verify they fail**

Run: `artisan test --filter=TransactionHistoryTest` → FAIL.

- [ ] **Step 3: Implement `TransactionController::index(Request $request)` and `Transaction::scopePaidOn()`**

Validate `date` as `nullable|date_format:Y-m-d`. The scope filters `status = paid` and `paid_at` within that local calendar day, converted to the stored timezone — this is the one line that the timezone test protects.

- [ ] **Step 4: Run to verify they pass** → PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: add daily transaction history with paid-only summary"
```

---

### Task 9: Prove the whole API by hand and document it

**Files:**
- Modify: `README.md`
- Test: `tests/Feature/` (full suite)

**Interfaces:**
- Consumes: every earlier task.
- Produces: a README section listing all 7 endpoints with a real request and real response for each, and a verified-working backend.

The spec's acceptance criteria are runtime claims, so this task runs the server and calls it for real — the test suite alone does not prove `artisan serve` works against XAMPP's MariaDB.

- [ ] **Step 1: Run the full suite**

Run: `"C:/xampp/php/php.exe" artisan test`
Expected: all tests PASS. Record the count.

- [ ] **Step 2: Serve and walk the real flow**

Start `artisan serve --host=0.0.0.0`. Then with `curl`, in order: login and keep the token → `GET /api/menu-items` and note one item's stock → `POST /api/transactions` for 2 of it → `POST .../complete` → `GET /api/menu-items` again and **confirm the stock dropped by exactly 2** → `GET /api/transactions?date=<today>` and confirm the transaction and the totals are there. Then create another and `cancel` it, and confirm it is absent from history and stock is unchanged.

- [ ] **Step 3: Paste the real requests and responses into the README**

Actual captured output, not invented examples. Include the seeded cashier credentials and the note that they are a local teaching account.

- [ ] **Step 4: Commit**

```bash
git add -A && git commit -m "docs: document the API with verified request and response examples"
```

---

## Not in this plan

The Flutter app, the `baseUrl` constants file, and the README's tap-to-MySQL-and-back integration diagram are plan 2. The diagram needs the Flutter class and file names to point at, so it is written once those exist rather than guessed here. Android SDK and JDK are deferred by the project owner; plan 2 verifies the app in Chrome.
