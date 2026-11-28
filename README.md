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

To reset everything to this seeded state: `"C:/xampp/php/php.exe" artisan migrate:fresh --seed` (from `backend/`). This erases every sale you have recorded.

## After pulling: run `migrate`

**Jalankan `php artisan migrate`, bukan `migrate:fresh`.** Use XAMPP's PHP, as everywhere in this README, from `backend/`:

```bash
"C:/xampp/php/php.exe" artisan migrate
```

`migrate` runs only the migrations your database has not run yet, and keeps your data. Two of them bring an existing database up to date for the menu photos: one adds the `menu_items.image` column, and one fills it in by item name and renames `Yakult` to `Minuman Yogurt`. Neither touches `transactions` or `transaction_items`. Sales recorded before the rename show the new name too, because a sale stores the price of each line but reads the name from `menu_items`.

Do not run `db:seed` again on a database that is already filled. It stops with a duplicate-key error, because its first step creates the cashier `kasir`, who already exists. The menu seeder has no such guard: run on its own (`db:seed --class=MenuItemSeeder`), or reached by `db:seed` after the `kasir` account has been removed, it adds all 22 items a second time.

**One exception, for very old databases.** Early in development some migrations were amended in place instead of being added as new ones. A database created before such a change silently lacks the unique index on `transaction_items (transaction_id, menu_item_id)`, and `migrate` cannot add it, because it has that migration recorded as already run. To check:

```bash
"C:/xampp/mysql/bin/mysql.exe" -u root ecomm -e "SHOW INDEX FROM transaction_items;"
```

A healthy database lists an index with `Non_unique` 0 that covers `transaction_id` and `menu_item_id`. Without it, the way to catch up is `"C:/xampp/php/php.exe" artisan migrate:fresh --seed`, which **drops every table**: all recorded sales are lost, and stock returns to its seeded values.

## Menu photos

21 of the 22 seeded items have a photo. Susu Kotak has none on purpose, and its card shows a "no photo" placeholder. The files are in `backend/public/images/menu/`. They come from Wikimedia Commons, and `backend/database/seeders/FOTO-SUMBER.md` credits each one (item, file, Commons title, author, license, file page).

A photo travels like this. The database stores only the file name (`menu_items.image`, null for no photo). The API turns it into a full address, `image_url`, using the host of the incoming request, so a tablet that reaches the server by the PC's LAN IP is given photo addresses on that same IP. The app uses the address it is given: it never builds one, and no menu photo is bundled with the app. When a photo cannot be loaded, the card shows the same placeholder and keeps working.

Chrome also needs a CORS header on each photo, which `backend/server.php` adds under `artisan serve` (restart it if it was started before that file existed); another web server, such as Apache, would need to add the header itself.

## Flutter app setup (`mobile/`)

The app is written in Flutter, Google's toolkit for building apps in the Dart language. You do not need to know Flutter beforehand: the folder map and the two traces below show where every piece lives. It runs on Chrome, an Android emulator, or a real tablet. Do the **Backend setup** first and leave `artisan serve` running, because the app has nothing to show without the API.

1. Install Flutter (https://docs.flutter.dev/install) and check it with `flutter doctor`. This project was built with Flutter 3.50.0 / Dart 3.14.0.

   **If `flutter` is "command not found", spell out the full path, the same way this README spells out XAMPP's PHP.** For example, if Flutter was unpacked to `C:\src\flutter`, then in Git Bash `flutter pub get` becomes `/c/src/flutter/bin/flutter pub get`. Every `flutter` command below can be written that way.
2. Go into the app folder:
   ```bash
   cd mobile
   ```
3. Download the app's libraries (Flutter's equivalent of `composer install`):
   ```bash
   flutter pub get
   ```
4. Check the API address. It lives in exactly one place, `mobile/lib/config.dart`, as `baseUrl`. Pick the value for where the app runs:

   | Where the app runs | `baseUrl` |
   |---|---|
   | Chrome on the same PC as XAMPP | `http://localhost:8000/api` |
   | Android emulator | `http://10.0.2.2:8000/api` |
   | Physical tablet on the same Wi-Fi | `http://<PC's LAN IP>:8000/api` |

   The file ships with the Chrome value, so for the quickest proof you change nothing. (`10.0.2.2` is the emulator's name for "the PC that is running me"; inside the emulator, `localhost` would mean the emulator itself.)
5. Run it in Chrome, the quickest proof that everything is wired up:
   ```bash
   flutter run -d chrome
   ```
   Log in as `kasir` / `kasir123`. You should see the menu: 12 items under Makanan and 10 under Minuman. Make the Chrome window at least 1024 pixels wide (see **The screens** below).

Running on Android additionally needs a JDK and the Android SDK. They are deliberately **not** installed yet; Chrome is enough for everything in this README. Install them only when you want the emulator or a real tablet.

To run the app's automated tests (220 tests in `mobile/test/`, no server needed) and the style checker:

```bash
flutter test
flutter analyze
```

### Things that surprise students

- **Import `material_ui`, not `flutter/material.dart`.** Flutter 3.50 moved its Material design library into a separate package, `package:material_ui/material_ui.dart`. It is a real dependency, listed in `mobile/pubspec.yaml`, and every file that draws UI imports it. Models, services and view models import no UI library at all, because of the layer rule in the folder map below: if a view model ever needs a `material_ui` import, a widget has leaked into layer 3. The old `package:flutter/material.dart` still compiles, but it is marked deprecated, so `flutter analyze` reports `deprecated_member_use`. Older tutorials, and AI assistants trained on them, will tell you to type the old import: change it to the new one.
- **The dependency list is deliberately tiny:** `flutter`, `material_ui`, `provider`, `http`, and nothing else. State management is `provider` plus Flutter's built-in `ChangeNotifier` (a base class meaning "I changed, tell my listeners"; every view model here extends it); HTTP is the plain `http` package. There is no code generation, no `freezed`, no `dio`, no `get_it`. This is on purpose, so you can read every line of the app.
- **The app is laid out for a tablet held sideways.** In a window narrower than 1024 logical pixels the working screen shows a message asking you to widen it, not a squeezed layout. That is deliberate. Only that screen does this: login has no such message, and the payment screen stacks its two halves.
- **The login lives in memory only.** The token is kept in a variable inside `ApiService` for as long as the app is running. There is no `shared_preferences` and no saved login, so reloading the browser tab (or restarting the app) means logging in again. This is a deliberate scope decision for a teaching project, not a bug.

## The screens

There are three: login, the working screen, and payment.

**The working screen** is three columns, designed for 1280×800:

| Column | Width | In Katalog | In Riwayat |
|---|---|---|---|
| Sidebar | 200 | "Kasir Kantin", Katalog, Riwayat, the cashier's name, Keluar | the same |
| Content | the rest | Makanan / Minuman picker, Muat ulang, the grid of photo cards | date arrows, Total Pemasukan, Jumlah Transaksi, the list of sales |
| Right panel | 320 | **Pesanan**: the order, its total and Bayar | the chosen sale in full |

- The order panel is always on screen in Katalog, so there is no separate cart screen. Tapping a card adds one, and the card then carries a badge with the quantity. The lines of a long order scroll inside the panel while the total and Bayar stay put.
- A card with 5 or fewer left shows its stock in the warning colour. A sold-out card is tinted, says "Habis" and cannot be tapped.
- Each visit to Riwayat starts on today with no sale chosen. Pressing Back on Riwayat returns to Katalog.
- Below 1024 logical pixels the three columns are replaced by one message. Widen the window again and the order, the section, the chosen category, and Riwayat's date and sale are still there.

**The payment screen** covers the whole window: the QR on the left, facing the student; on the right, for the cashier, the countdown, the total, the order lines and the buttons. In a window narrower than 1024 the two halves stack and the page scrolls instead, so the buttons stay reachable.

## What is in `mobile/lib`

The app has four layers. Each one has a single job, and each one is **forbidden** from doing the job of another. When you are unsure where a new line of code goes, ask which job it is.

```text
mobile/lib/
  main.dart                  Starts the app, creates the shared objects (ApiService, the login
                             and catalogue view models) and decides: logged in -> the working
                             screen, else -> login.
  config.dart                The ONLY place the API address (baseUrl) is written.
  format.dart                Small display helpers: rupiah ("Rp23.000"), dates, times.
  theme/
    app_theme.dart           The colours and shapes of the app. The ONLY place a hex colour
                             is written.

  models/                    LAYER 1: plain data. One class per kind of JSON the server sends.
                             Forbidden: HTTP, screens, state.
    menu_item.dart           One menu item: id, name, category, price, stock, imageUrl.
    cart_line.dart           One row of the cart: a menu item and a quantity (never sent by
                             the server).
    transaction.dart         One sale: id, status, total, paid_at and its items.
    transaction_item.dart    One line inside a sale (the "items" list in the JSON).
    daily_summary.dart       The history payload: one day's income, count and sales.

  services/                  LAYER 2: talking to the server.
                             Forbidden: screens, state. The ONLY place that calls the API.
    api_service.dart         One method per endpoint. Adds the token. Turns every failure
                             into an ApiException.
    api_exception.dart       An error whose message is already a sentence the cashier can read.

  viewmodels/                LAYER 3: the state a screen needs, and the app's rules.
                             Forbidden: widgets, HTTP (they call ApiService instead).
    auth_view_model.dart     Login / logout state.
    catalog_view_model.dart  The menu, the cart, and checkout().
    payment_view_model.dart  One pending sale, finished by complete() or cancel(), and its
                             60-second countdown.
    history_view_model.dart  The selected date, that day's summary and the chosen sale.

  views/                     LAYER 4: what the cashier sees and touches.
                             Forbidden: business rules, API calls, building URLs. A view
                             shows state and calls view model methods.
    login_view.dart          The login form.
    home_view.dart           The working screen: switches between Katalog and Riwayat, and
                             carries out Bayar.
    payment_view.dart        The QR code and countdown, with Selesai, Ubah pesanan and Batal.
    widgets/
      app_shell.dart                  The three columns and the sidebar; the narrow-window
                                      message.
      catalog_pane.dart               Katalog's content: category picker, Muat ulang, grid.
      order_panel.dart                Katalog's right panel: the order, the total and Bayar.
      menu_card.dart                  One tile in the menu grid.
      menu_image.dart                 A card's photo, or its placeholder.
      history_pane.dart               Riwayat's content: date, summary, list of sales.
      transaction_detail_panel.dart   Riwayat's right panel: one sale in full.
```

The three rules, one line each: **no API calls outside `services/`**, **no business rules in `views/`**, **no server address outside `config.dart`**. (The one other thing that goes over the network is a photo: `Image.network` in `menu_image.dart` fetches the `image_url` it was handed. And the endpoint *paths* — `/transactions`, `/menu-items` — do live in `api_service.dart`, next to the method that calls each one; it is the address of the server that has exactly one home. The money rule goes one step further: the *total* is decided by the server, not by the app. See the trace below.)

The one asset is `mobile/assets/qr_dummy.png`, the QR picture shown on the payment screen. Tests are in `mobile/test/` (17 files).

## Following one request: the press of Bayar

This is the most useful page in the project. Read it with the files open: every box names a real file and the real method inside it, so you can Ctrl+click from one box to the next in your editor. The top half of each diagram is the app (Dart), the middle is the server (PHP), and the bottom is the answer coming back to the app.

```text
 THE APP (Flutter / Dart)
 ------------------------------------------------------------------------------------------
 [1] mobile/lib/views/widgets/order_panel.dart
     OrderPanel                    The cashier presses "Bayar". The panel only calls onPay,
          |                        which the screen around it supplied:
          |                        mobile/lib/views/home_view.dart, _HomeViewState._pay()
          |
          v
 [2] mobile/lib/viewmodels/catalog_view_model.dart
     CatalogViewModel.checkout()   Refuses an empty cart or a double press. Sets isSubmitting
          |                        = true, then notifyListeners() so the button shows a spinner.
          |                        While it is true the order is locked (see below).
          v
 [3] mobile/lib/services/api_service.dart
     ApiService.createTransaction(lines)
          |                        Sends ONLY ids and quantities. No price, no total.
          |    -> _post('/transactions', ...) -> _headers(hasBody: true)
          |                        *** TOKEN IS ATTACHED HERE ***  This one helper is the only
          |                        place "Authorization: Bearer <token>" is written in the app.
          |
          |  POST http://localhost:8000/api/transactions        (baseUrl from config.dart)
          |  Authorization: Bearer 1|dC9jD07E...
          |  {"items":[{"menu_item_id":1,"quantity":2},{"menu_item_id":13,"quantity":1}]}
          v
 ==========================================  network  =====================================
 THE SERVER (Laravel / PHP)
 ------------------------------------------------------------------------------------------
 [4] backend/routes/api.php
     Route::post('/transactions', [TransactionController::class, 'store'])
          |                        The route sits inside Route::middleware('auth:sanctum')
          |                        (middleware = code that runs before the controller and can
          |                        stop the request).
          v
     auth:sanctum                  Looks the token up. Missing or revoked token -> 401, and the
          |                        request stops here. The controller never runs.
          v
 [5] backend/app/Http/Requests/StoreTransactionRequest.php
     rules()                       Is the cart well formed? "items" present, each menu_item_id
          |                        exists, quantity >= 1. If not -> 422 with Indonesian messages.
          v
 [6] backend/app/Http/Controllers/TransactionController.php
     store()
       a. merge duplicate lines into one quantity per menu item
       b. read the menu items:  MenuItem::whereIn(...)        <- backend/app/Models/MenuItem.php
                                (SELECT from menu_items)
       c. stock check: asking for more than is in stock -> 422, nothing is created
       d. *** THE SERVER COMPUTES THE MONEY HERE ***
          price    = the price in the menu_items row     (never the app's number)
          subtotal = price x quantity,  total = sum of subtotals
       e. DB::transaction( ... )   header and lines are saved together, or not at all:
            Transaction::create(['total' => ...])   INSERT INTO transactions
                                                    <- backend/app/Models/Transaction.php
            $transaction->items()->create($line)    INSERT INTO transaction_items (one per line)
                                                    <- backend/app/Models/TransactionItem.php
          |                        status starts as "pending". Stock is NOT touched yet.
          v
 [7] backend/app/Http/Resources/TransactionResource.php
     toArray()                     Turns the saved rows into JSON (adds each item's name).
          |
          |  201 Created
          |  {"data":{"id":8,"status":"pending","total":23000,"paid_at":null,"items":[...]}}
          v
 ==========================================  network  =====================================
 BACK IN THE APP
 ------------------------------------------------------------------------------------------
 [3] ApiService._readBody() then Transaction.fromJson(body['data'])
          |                        mobile/lib/models/transaction.dart. JSON text becomes a
          |                        Dart object. Any error code becomes an ApiException instead.
          v
 [2] CatalogViewModel.checkout()   returns the Transaction. In its finally block: isSubmitting
          |                        = false, then notifyListeners().
          |                        *** notifyListeners() REDRAWS WIDGETS ALREADY ON SCREEN ***
          |                        It tells every widget listening (through provider) "my state
          |                        changed, rebuild". Here that turns the spinner back into the
          |                        word "Bayar". It does not open another screen (see [1]).
          v
 [1] _HomeViewState._pay()         Receives the Transaction and calls
          |                        navigator.push(PaymentView(transaction: ...)).
          |                        Moving to another screen is an explicit Navigator call,
          |                        not something notifyListeners() does.
          |                        push, not pushReplacement: the order screen stays
          |                        underneath so "Ubah pesanan" can come back to it.
          |                        (No Transaction, only an error: a SnackBar says why.)
          v
 [8] mobile/lib/views/payment_view.dart
     PaymentView                   Creates its own PaymentViewModel around the Transaction and
                                   starts its 60-second countdown. Draws the total and the
                                   order lines from the server (formatRupiah) and the QR
                                   picture assets/qr_dummy.png. Three buttons: Selesai,
                                   Ubah pesanan, Batal.
```

**The order is locked while Bayar is in flight.** The sale already sent holds the order as it was, and finishing a sale empties the whole cart, so an item added in that moment would be dropped without being charged. Until the server answers, `addToCart()`, `increase()` and `decrease()` do nothing, and `HomeView` ignores a switch to Riwayat.

Three places where students most often get lost:

1. **Where the token is attached:** `ApiService._headers(hasBody:)` in box [3]. It is the only place a request is given the token. Two other lines own its lifetime, both deliberate: `ApiService.login()` stores it, and `AuthViewModel.endSession()` clears it when the server answers `401`. If a request comes back `401`, look here first, then check that you logged in.
2. **Where the money is computed:** box [6] step d, on the server. The app sends only `menu_item_id` and `quantity`; even if someone edited the app to send `"price": 1`, `store()` would never read it. The app shows the total it receives back.
3. **Where `notifyListeners()` redraws the screen, and where it does not:** box [2]. A view model never draws anything; it changes a variable and calls `notifyListeners()`. Widgets that subscribe to it through `provider` rebuild themselves in response: `context.watch` rebuilds the whole widget that calls it, while `Consumer` rebuilds only the part you wrap in it. That redraws widgets that are *already on screen*, here the Bayar button. Moving to a *different* screen is a separate mechanism, a `Navigator` call (box [1]). If you change state and forget `notifyListeners()`, the data is right but the screen stays old; if a screen fails to open, look for the `Navigator` call, not for `notifyListeners()`.

## Following Selesai: where the stock really goes down

`Bayar` only creates a *pending* sale. The cashier presses `Selesai` after seeing the student pay, and that is where the project's one real business rule lives: **stock is checked again and deducted, under a lock, all or nothing.** Same reading style as above.

```text
 THE APP
 ------------------------------------------------------------------------------------------
 [1] mobile/lib/views/payment_view.dart
     PaymentView -> _complete()    The cashier presses "Selesai".
          |
          v
 [2] mobile/lib/viewmodels/payment_view_model.dart
     PaymentViewModel.complete() -> _submit()
          |                        Stops the countdown for good. One isSubmitting flag guards
          |                        every button. notifyListeners() shows the spinner on
          |                        Selesai.
          v
 [3] mobile/lib/services/api_service.dart
     ApiService.completeTransaction(id)
          |                        _post('/transactions/$id/complete'), same token header
          |  POST http://localhost:8000/api/transactions/8/complete        (body: an empty {})
          v
 ==========================================  network  =====================================
 THE SERVER
 ------------------------------------------------------------------------------------------
 [4] backend/routes/api.php
     Route::post('/transactions/{transaction}/complete', [TransactionController::class, 'complete'])
          |                        auth:sanctum again; Laravel also loads Transaction 8 for us.
          v
 [5] backend/app/Http/Controllers/TransactionController.php
     complete()
       Step 1  quick look: not "pending" any more? -> 409 "sudah selesai dibayar"
       Step 2  DB::transaction( ... )      everything below succeeds together or not at all
          Transaction::lockForUpdate()->findOrFail(id)
              SELECT ... FOR UPDATE on the transaction. A second press on Selesai WAITS here,
              then sees "paid" and is refused. This stops a double tap taking stock twice.
          MenuItem::whereIn(...)->lockForUpdate()->get()
              SELECT ... FOR UPDATE on every menu item in the sale. Nobody else can change
              their stock while we look at it.
          check EVERY item: quantity > stock for any of them?
              yes -> change nothing, answer 409 with the list of short items
          *** THE ONE REAL BUSINESS RULE: stock only ever goes down here ***
          MenuItem::where('id', ..)->where('stock', '>=', qty)->decrement('stock', qty)
              UPDATE menu_items SET stock = stock - qty WHERE id = .. AND stock >= qty
              (model: backend/app/Models/MenuItem.php)
          $locked->update(['status' => 'paid', 'paid_at' => now()])
              UPDATE transactions SET status = 'paid', paid_at = ...
              (model: backend/app/Models/Transaction.php)
       Step 3  report: success -> 200, not pending -> 409, short stock -> 409 with items
          |
          v
 [6] backend/app/Http/Resources/TransactionResource.php
     toArray()                     the same JSON shape as before, now "status":"paid" and a
          |                        real "paid_at".
          |  200 OK {"data":{"id":8,"status":"paid", ... }}
          v
 ==========================================  network  =====================================
 BACK IN THE APP
 ------------------------------------------------------------------------------------------
 [3] ApiService.completeTransaction()   -> Transaction.fromJson(body['data'])
          |
          v
 [2] PaymentViewModel._submit()    Replaces its transaction with the paid one, then
          |                        notifyListeners(). complete() returns true.
          v
 [1] PaymentView._complete()       true  -> _endSale(): navigator.popUntil() back to the
                                            order screen with a "Transaksi selesai." snackbar, then
                                            catalog.finishSale() (clears the cart and reloads
                                            the menu with GET /menu-items, so the smaller stock
                                            shows). A failed reload gets its own snackbar.
                                   false -> stay on this screen and show a dialog with the
                                            server's sentence (a 409 also reloads the menu),
                                            because the sale is still pending and Batal has to
                                            stay available. The one exception is a 401: the
                                            token is dead, so _endSession() unwinds to the
                                            login screen instead of waiting here forever.
```

## The third button: Ubah pesanan

The student says "add one more" when the QR is already on screen, or the cashier typed 2 where they meant 1. Without a way back, the only exit is Batal — which ends the sale *and* empties the cart, so the whole order has to be rung again.

**Ubah pesanan** calls exactly the same endpoint as Batal, `POST /transactions/{id}/cancel`. The server cannot tell the two buttons apart, and does not need to: the sale becomes `failed` and is kept either way. The whole difference lives in the app:

| | Batal | Ubah pesanan |
|---|---|---|
| Transaction on the server | `failed`, kept | `failed`, kept |
| Stock | untouched | untouched |
| The cart | emptied | **kept** |
| Where the cashier lands | the order screen, with an empty order | the order screen, **with the order still in it** |
| Stock re-read first | yes (`finishSale`) | yes (`loadMenuItems`) |

That is worth sitting with for a moment, because it is the clearest example in the project of a rule the spec insists on: **the server owns what is true, the app owns what the cashier sees.** One HTTP call, two behaviours, no new endpoint.

Pressing Bayar again creates a **new** transaction with a **new id**. A sale is never edited in place.

Two consequences worth knowing:

- **The stock is re-read before the cashier edits.** `loadMenuItems()` runs `_syncCartWithStock()`, which re-points every cart line at the fresh menu row and clamps any quantity that is now above stock. So if someone sold the kitchen down while this sale sat on the QR screen, the order shrinks to what can actually be filled — and the cashier sees that in the order panel, instead of finding out at Selesai.
- **Every press leaves a `failed` row.** Edit three times and the day's data holds three `failed` rows and one `paid`. So `failed` no longer means only "the student did not pay"; it also means "the cashier fixed the order", or "the payment time ran out" (next section). That is a deliberate trade the project owner made — a noisy trail beats an order change that was never recorded. Remember it when tracing a till difference. (`failed` rows never appear in Riwayat, so the history screen is unaffected.)

Two failures are handled differently from the normal path, both for the same reason — there is no back button here, so a button that does nothing would trap the cashier:

- **409** means the sale is no longer `pending`: the server has already paid or already cancelled it. There is no order left to edit, so the sale is closed out and the cart is emptied. Editing an order whose money is already in is how a till ends the day short.
- **401** means the token is dead, so the app returns to the login screen.

Any other failure — a 500, a dead network — may well have left the sale `pending`, so the screen stays put and the cashier can try again.

## The 60-second countdown

The payment screen gives a sale 60 seconds, shown as `MM:SS` above a bar that empties. Below 15 seconds both turn to the warning colour. The clock lives in `PaymentViewModel` (`startCountdown()`, `countdownSeconds`), and is cancelled when the screen goes away.

**The cashier's first action stops it for good.** Pressing Selesai, Ubah pesanan or Batal stops the clock before the request is sent, and it never starts again on that screen, even if the request fails. Otherwise a Selesai pressed at the last second could be followed by the clock cancelling a sale that had just been paid.

**If nobody presses anything, the sale is cancelled** — never counted as paid. The app does what Ubah pesanan does: `POST /transactions/{id}/cancel`, back to the order screen with the cart **kept**, the stock re-read, and the message "Waktu pembayaran habis. Pesanan masih tersimpan." Pressing Bayar again creates a new transaction.

**If that cancel fails** (a 500, a dead network), the sale may still be `pending`, so the app does not claim it was cancelled. It stays on the payment screen at `00:00`, disables Selesai, and shows **Coba lagi** to send the cancel again. Ubah pesanan and Batal still work.

Two answers are treated as they are for Ubah pesanan. A **401** returns to the login screen. A **409** means the sale is no longer `pending`, so it is closed out: **the cart is emptied** and the server's sentence is shown. That also happens if an earlier cancel reached the server but its answer was lost on the way back: Coba lagi is then answered with 409, and the order has to be entered again.

The time left is worked out from the `tick` of a one-second timer, which counts the one-second periods that have passed, including any in which the timer could not fire. If the device or browser holds the timer back, the clock catches up the next time it fires instead of running longer. Nothing happens before then, so an overdue sale is cancelled at that firing. Time a device spends fully asleep may not be counted.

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

**Note on the captured examples:** the JSON examples below for `POST /transactions`, `/complete`, `/cancel` and `GET /transactions` were captured before the `paid_at` field existed, so they do not show it. The real responses carry it: every transaction object has `id`, `status`, `total`, `paid_at` and `items`, where `paid_at` is an ISO 8601 timestamp once the sale is paid and `null` otherwise (the Bayar trace above shows it).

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

Token required. Returns all 22 items; `category` is `food` or `drink`, and `image_url` is the full address of the photo, on the host the request was sent to, or `null` for an item without one. The list is shortened here. (`image_url` is newer than this capture: its values below were added by hand, following `MenuItemResource`.)

```bash
curl http://127.0.0.1:8000/api/menu-items \
  -H "Accept: application/json" -H "Authorization: Bearer <token>"
```

```json
// 200 OK
{"data":[
  {"id":1,"name":"Nasi Goreng","category":"food","price":10000,"stock":15,
   "image_url":"http://127.0.0.1:8000/images/menu/nasi-goreng.jpg"},
  {"id":2,"name":"Nasi Ayam Geprek","category":"food","price":13000,"stock":12,
   "image_url":"http://127.0.0.1:8000/images/menu/nasi-ayam-geprek.jpg"},
  {"id":3,"name":"Mie Ayam","category":"food","price":12000,"stock":10,
   "image_url":"http://127.0.0.1:8000/images/menu/mie-ayam.jpg"},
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

The `errors` entries are fully Indonesian and safe to show to a cashier; the `(and 1 more error)` suffix is English. The same applies to the empty-cart case (`errors.items`) and to the over-stock error shown above. The 401 body (`Unauthenticated.`) is also English, so the app never shows it: `ApiService._readBody` answers a 401 with its own sentence (`Sesi Anda sudah berakhir. Silakan login lagi.`), and the payment screen — which has no back button — calls `AuthViewModel.endSession()` on a 401, which drops the session and brings the login screen back.

## Seeing the sold-out state ("Habis")

Every one of the 22 seeded items has stock above zero, so the catalogue's sold-out "Habis" card is not visible out of the box. To reach it, either:

- sell an item out through the API: create and complete transactions until its `stock` hits 0 (for example Soto Ayam, id 5, starts at 8), or
- set one item's stock to 0 directly:
  ```bash
  "C:/xampp/mysql/bin/mysql.exe" -u root ecomm -e "UPDATE menu_items SET stock = 0 WHERE id = 5;"
  ```

Then press Muat ulang in the app. `migrate:fresh --seed` restores the original stock, and erases every recorded sale.

## Replacing the QR image

The payment screen shows `mobile/assets/qr_dummy.png`, a placeholder. Before real use, replace that file with the canteen's real QRIS image under the **same name**, then stop and restart `flutter run` (assets are bundled at **build** time, so a hot reload will not pick up a new file — the running app is still serving the bundle it was built with).

Crop the picture to a **square** around the code first. The screen draws it in a square box, so a tall QRIS poster is shrunk to fit, with empty space at the sides and a smaller code for the student to scan.

## Stock numbers versus sample sales

The stock numbers in the seeder (for example Nasi Goreng 15) are the *current* stock. The sample transactions are historical records, so they do not take stock down a second time. Only a real `Selesai` press does, as the second trace shows.
