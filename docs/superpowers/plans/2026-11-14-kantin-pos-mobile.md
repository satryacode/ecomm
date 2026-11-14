# Kantin POS — Flutter MVVM Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Flutter tablet POS front end in `mobile/` and wire it to the finished Laravel backend, so a cashier can log in, fill a cart from the catalogue, show a dummy QR, press Selesai or Batal, and read the day's history.

**Architecture:** Four explicit layers named by folder — `models/` (JSON ↔ Dart, the only place JSON is read), `services/` (one class holding every HTTP call), `viewmodels/` (`ChangeNotifier`, one per screen), `views/` (widgets only, no HTTP and no business rules). `provider` wires them; nothing else does. The backend is already built, reviewed and tested — this plan does not change it.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, `provider`, `http`. Nothing else.

**Spec:** `docs/superpowers/specs/2026-11-14-kantin-pos-design.md`

**Backend plan (already executed):** `docs/superpowers/plans/2026-11-14-kantin-pos-backend.md`

---

## Global Constraints

- **Flutter is not on `PATH` in every shell on this machine.** Always invoke it as `C:\src\flutter\bin\flutter` (bash: `/c/src/flutter/bin/flutter`). Version 3.50.0 stable, Dart 3.14.0.
- **Work in `D:\Projects\ecomm\mobile`.** The Flutter package name is `kantin_pos`; the directory is `mobile`.
- **Dependencies are exactly `material_ui`, `provider` and `http`**, plus the `flutter_test` / `flutter_lints` the scaffold brings. Commit `pubspec.lock`. **Forbidden as a direct dependency or import:** Riverpod, Bloc/flutter_bloc, Dio, Retrofit, get_it, injectable, freezed, json_serializable, build_runner, `intl`, shared_preferences, qr_flutter, flutter_svg, any code generator. (`intl` and `cupertino_ui` arrive transitively under `material_ui`; that is unavoidable and fine. No file in `lib/` may import them — `lib/format.dart` stays hand-written, and its tests pin that.)
- **Import Material from `package:material_ui/material_ui.dart`, never from `package:flutter/material.dart`.** As of Flutter v3.47 the old library carries `@Deprecated('Use package:material_ui/material_ui.dart instead')`, so every file importing it draws a deprecation notice. `material_ui` is the official Flutter Material package from `flutter/packages` and is a drop-in: it re-exports `package:flutter/widgets.dart` plus the same widget tree. Do **not** silence the deprecation with an `analysis_options.yaml` ignore — a project-wide `deprecated_member_use: ignore` would also hide real deprecations in our own code, and this is material students will read and copy. The README must mention the move, because a student following an older tutorial will type the deprecated import and wonder why their IDE strikes it through.
- **Anti-goal #1 from the spec, in the project owner's own words: "kalau kodenya pakai abstraksi rumit, mahasiswa malah bingung."** No `abstract class` or interface with a single implementation, no generics beyond `List<T>` / `Future<T>` / `Map<String, dynamic>`, no DI container, no base class shared between ViewModels, no `mixin`. If a student cannot answer "where does this call go next?" by Ctrl+clicking, it is wrong.
- **Four folders under `lib/`, no others:** `models/`, `services/`, `viewmodels/`, `views/` (plus `views/widgets/`), and the two flat files `lib/config.dart` and `lib/format.dart`.
- **One ViewModel per screen:** login, catalogue+cart, payment, history. Views call ViewModel methods; a View never imports `http` or anything from `services/`.
- **`baseUrl` lives only in `lib/config.dart`.** No other file may contain a URL or a port number.
- **UI text is Indonesian. Identifiers, class names, file names and code comments are English.**
- **Money is `int` rupiah — no decimals, no cents.**
- **The API's categories are the literal strings `food` and `drink`; its statuses are `pending`, `paid`, `failed`.**
- **Laravel resource responses are wrapped in `data`.** `GET /menu-items` answers `{"data":[...]}` and `GET /transactions?date=` answers `{"data":{...}}`. `POST /transactions` and the complete/cancel endpoints answer `{"data":{...}}` too.
- **`C:\src\flutter\bin\flutter analyze` must report "No issues found!" at every commit.** A commit with analyzer output is not done.
- **Test command:** `C:\src\flutter\bin\flutter test`, run from `mobile/`.
- **Do not modify anything under `backend/`.** It is finished, reviewed and green at 67 tests / 307 assertions, and CORS is already open for `api/*`. If a backend change looks necessary, stop and say so instead of editing.
- **Branch:** keep committing to the current branch `feat/kantin-backend`. Conventional Commits. Commit at the end of every task, once tests and `analyze` are green.
- **The backend dev server for manual checks is `C:\xampp\php\php.exe artisan serve` run from `backend/`, serving `http://localhost:8000`.** The project's PHP is XAMPP's 8.2.12 — never the `php` on `PATH`, which has no openssl.

## Review Focus

1. **Backend not running, or `baseUrl` wrong** — the cashier must see a readable Indonesian sentence naming `lib/config.dart`, never a Dart exception, a stack trace, or "XMLHttpRequest error". Pinned in Task 3.
2. **Double tap on Bayar, Selesai or Batal** — would create two pending transactions or decrement stock twice. Every ViewModel method that writes must refuse re-entry while a request is in flight. Pinned in Tasks 5 and 7.
3. **Stock is short when Selesai is pressed (HTTP 409)** — the transaction must stay `pending`, the dialog must carry the server's own sentence naming the item and its real stock, the catalogue must refresh, and Batal must still work afterwards. Pinned in Task 7.
4. **The quantity cap must follow the server's stock, not the snapshot taken when the item was first tapped** — after any catalogue refresh, cart quantities are clamped to current stock and lines for sold-out items are dropped. Pinned in Task 5.
5. **A date with no sales, including a future date** — the history screen shows `Rp0`, `0 transaksi` and an empty-state message. That is a valid answer, not an error. Pinned in Task 8.

---

### Task 1: Project scaffold, server address, and formatting helpers

**Files:**
- Create: `mobile/` (via `flutter create`)
- Create: `mobile/lib/config.dart`
- Create: `mobile/lib/format.dart`
- Delete: `mobile/test/widget_test.dart` (the scaffold's placeholder)
- Test: `mobile/test/format_test.dart`

**Interfaces:**
- Consumes: nothing.
- Produces: `const String baseUrl` in `lib/config.dart`; and in `lib/format.dart` the four top-level functions `String formatRupiah(int amount)`, `String formatDateParam(DateTime date)`, `String formatDateIndonesian(DateTime date)`, `String formatTime(DateTime dateTime)`.

- [ ] **Step 1: Create the project**

```bash
cd /d/Projects/ecomm
/c/src/flutter/bin/flutter create --project-name kantin_pos --org id.sch.kantin --platforms=web,android mobile
cd mobile
/c/src/flutter/bin/flutter pub add provider http
```

Then delete `mobile/test/widget_test.dart` and reduce `mobile/lib/main.dart` to a `void main() {}` placeholder — Task 4 writes the real one. Do **not** add an `assets:` section to `pubspec.yaml` yet: the directory stays empty until Task 7, and Flutter fails the build on an empty declared asset directory.

- [ ] **Step 2: Write `lib/config.dart`**

One line, `const String baseUrl = 'http://localhost:8000/api';`, with a comment block above it listing the three values a student may need — the spec names this the number-one source of student frustration, so it is documented where the value lives:

| Where the app runs | `baseUrl` |
|---|---|
| Chrome on the same PC as XAMPP | `http://localhost:8000/api` |
| Android emulator | `http://10.0.2.2:8000/api` |
| Physical tablet on the same Wi-Fi | `http://<PC's LAN IP>:8000/api` |

- [ ] **Step 3: Write the failing test `test/format_test.dart`**

```dart
test('formatRupiah groups thousands with dots', () {
  expect(formatRupiah(0), 'Rp0');
  expect(formatRupiah(500), 'Rp500');
  expect(formatRupiah(3000), 'Rp3.000');
  expect(formatRupiah(10000), 'Rp10.000');
  expect(formatRupiah(92000), 'Rp92.000');
  expect(formatRupiah(1234567), 'Rp1.234.567');
});

test('formatDateParam is the YYYY-MM-DD the API expects', () {
  expect(formatDateParam(DateTime(2026, 11, 14)), '2026-11-14');
  expect(formatDateParam(DateTime(2026, 1, 5)), '2026-01-05');
});

test('formatDateIndonesian names the weekday and month in Indonesian', () {
  expect(formatDateIndonesian(DateTime(2026, 11, 14)), 'Sabtu, 14 November 2026');
  expect(formatDateIndonesian(DateTime(2026, 1, 5)), 'Senin, 5 Januari 2026');
});

test('formatTime is zero-padded 24-hour', () {
  expect(formatTime(DateTime(2026, 11, 14, 13, 42)), '13:42');
  expect(formatTime(DateTime(2026, 11, 14, 9, 5)), '09:05');
});
```

- [ ] **Step 4: Run it and watch it fail**

Run: `/c/src/flutter/bin/flutter test test/format_test.dart`
Expected: FAIL — `format.dart` does not exist.

- [ ] **Step 5: Implement `lib/format.dart`**

Four top-level functions, no class. `formatRupiah` inserts a `.` every three digits from the right. The Indonesian names come from two `const List<String>` in this file: `_dayNames`, indexed by `DateTime.weekday - 1` and starting at `Senin`, and `_monthNames`, indexed by `month - 1` and starting at `Januari`. No `intl`: it is a whole dependency for seven and twelve words, and the teaching value is in reading the code.

- [ ] **Step 6: Run the tests and the analyzer**

Run: `/c/src/flutter/bin/flutter test` then `/c/src/flutter/bin/flutter analyze`
Expected: all tests pass; "No issues found!"

- [ ] **Step 7: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): scaffold Flutter project with baseUrl and format helpers"
```

---

### Task 2: Models — the only place JSON becomes Dart

**Files:**
- Create: `mobile/lib/models/menu_item.dart`
- Create: `mobile/lib/models/cart_line.dart`
- Create: `mobile/lib/models/transaction_item.dart`
- Create: `mobile/lib/models/transaction.dart`
- Create: `mobile/lib/models/daily_summary.dart`
- Test: `mobile/test/models_test.dart`

**Interfaces:**
- Consumes: nothing.
- Produces exactly these signatures — every later task depends on them:

```dart
class MenuItem {
  final int id; final String name; final String category; final int price; final int stock;
  const MenuItem({required this.id, required this.name, required this.category,
                  required this.price, required this.stock});
  factory MenuItem.fromJson(Map<String, dynamic> json);
  bool get isSoldOut;        // stock == 0
  bool get isFood;           // category == 'food'
}

class CartLine {                       // never sent by the server; built in the app
  MenuItem menuItem;                   // mutable: refreshed from the server, see Task 5
  int quantity;
  CartLine({required this.menuItem, required this.quantity});
  int get subtotal;                    // menuItem.price * quantity
  Map<String, dynamic> toJson();       // {'menu_item_id': ..., 'quantity': ...}
}

class TransactionItem {
  final int menuItemId; final String name; final int quantity; final int price; final int subtotal;
  const TransactionItem({ /* all required and named */ });
  factory TransactionItem.fromJson(Map<String, dynamic> json);
}

class Transaction {
  final int id; final String status; final int total;
  final DateTime? paidAt;              // null until the sale is completed
  final List<TransactionItem> items;
  const Transaction({ /* all required and named */ });
  factory Transaction.fromJson(Map<String, dynamic> json);
  bool get isPending;                  // status == 'pending'
}

class DailySummary {
  final String date; final int totalIncome; final int transactionCount;
  final List<Transaction> transactions;
  const DailySummary({ /* all required and named */ });
  factory DailySummary.fromJson(Map<String, dynamic> json);
}
```

- [ ] **Step 1: Write the failing test `test/models_test.dart`**

Use the backend's real response bodies verbatim as the fixtures.

```dart
test('MenuItem.fromJson reads one catalogue card', () {
  final item = MenuItem.fromJson({
    'id': 1, 'name': 'Nasi Goreng', 'category': 'food', 'price': 10000, 'stock': 15,
  });
  expect(item.id, 1);
  expect(item.name, 'Nasi Goreng');
  expect(item.price, 10000);
  expect(item.stock, 15);
  expect(item.isFood, isTrue);
  expect(item.isSoldOut, isFalse);
});

test('MenuItem with zero stock is sold out', () {
  final item = MenuItem.fromJson(
      {'id': 9, 'name': 'Lumpia', 'category': 'food', 'price': 5000, 'stock': 0});
  expect(item.isSoldOut, isTrue);
});

test('Transaction.fromJson reads a pending sale with no paid_at', () {
  final tx = Transaction.fromJson({
    'id': 8, 'status': 'pending', 'total': 23000, 'paid_at': null,
    'items': [
      {'menu_item_id': 1, 'name': 'Nasi Goreng', 'quantity': 2, 'price': 10000, 'subtotal': 20000},
      {'menu_item_id': 13, 'name': 'Es Teh Manis', 'quantity': 1, 'price': 3000, 'subtotal': 3000},
    ],
  });
  expect(tx.id, 8);
  expect(tx.isPending, isTrue);
  expect(tx.total, 23000);
  expect(tx.paidAt, isNull);
  expect(tx.items, hasLength(2));
  expect(tx.items.first.name, 'Nasi Goreng');
  expect(tx.items.first.subtotal, 20000);
});

test('Transaction.fromJson parses the paid_at the server sends', () {
  final tx = Transaction.fromJson({
    'id': 8, 'status': 'paid', 'total': 23000,
    'paid_at': '2026-11-14T13:42:07+07:00', 'items': [],
  });
  expect(tx.isPending, isFalse);
  expect(tx.paidAt, isNotNull);
  expect(tx.paidAt!.toUtc(), DateTime.utc(2026, 11, 14, 6, 42, 7));
});

test('DailySummary.fromJson reads the history screen payload', () {
  final summary = DailySummary.fromJson({
    'date': '2026-11-14', 'total_income': 92000, 'transaction_count': 2,
    'transactions': [
      {'id': 7, 'status': 'paid', 'total': 50000, 'paid_at': '2026-11-14T13:42:07+07:00', 'items': []},
      {'id': 6, 'status': 'paid', 'total': 42000, 'paid_at': '2026-11-14T10:01:00+07:00', 'items': []},
    ],
  });
  expect(summary.date, '2026-11-14');
  expect(summary.totalIncome, 92000);
  expect(summary.transactionCount, 2);
  expect(summary.transactions, hasLength(2));
  expect(summary.transactions.first.id, 7);
});

test('DailySummary.fromJson accepts a day with no sales', () {
  final summary = DailySummary.fromJson({
    'date': '2026-11-20', 'total_income': 0, 'transaction_count': 0, 'transactions': [],
  });
  expect(summary.totalIncome, 0);
  expect(summary.transactionCount, 0);
  expect(summary.transactions, isEmpty);
});

test('CartLine computes a subtotal and serialises only what the API reads', () {
  final line = CartLine(
    menuItem: const MenuItem(id: 1, name: 'Nasi Goreng', category: 'food', price: 10000, stock: 15),
    quantity: 3,
  );
  expect(line.subtotal, 30000);
  expect(line.toJson(), {'menu_item_id': 1, 'quantity': 3});
});
```

- [ ] **Step 2: Run it and watch it fail**

Run: `/c/src/flutter/bin/flutter test test/models_test.dart`
Expected: FAIL — the model files do not exist.

- [ ] **Step 3: Implement the five model files**

Plain classes, one per file, with the signatures in the Interfaces block. `paidAt` is `json['paid_at'] == null ? null : DateTime.parse(json['paid_at'] as String)`. Lists use `(json['items'] as List).map((e) => X.fromJson(e as Map<String, dynamic>)).toList()`. `toJson` exists only on `CartLine`, because that is the only object the app ever sends.

- [ ] **Step 4: Run the tests and the analyzer**

Run: `/c/src/flutter/bin/flutter test` then `/c/src/flutter/bin/flutter analyze`
Expected: all pass; "No issues found!"

- [ ] **Step 5: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): add models that translate the API's JSON"
```

---

### Task 3: ApiService — the one class that talks HTTP

**Files:**
- Create: `mobile/lib/services/api_exception.dart`
- Create: `mobile/lib/services/api_service.dart`
- Test: `mobile/test/api_service_test.dart`

**Interfaces:**
- Consumes: `baseUrl` from Task 1; every model from Task 2.
- Produces:

```dart
class ApiException implements Exception {
  final String message;      // always a sentence a cashier can read, in Indonesian
  final int? statusCode;     // null when the request never reached the server
  const ApiException(this.message, {this.statusCode});
  @override String toString() => message;
}

class ApiService {
  ApiService({http.Client? client});   // the optional client is what the tests inject
  String? token;                       // set by login(), cleared by logout()

  Future<String> login({required String username, required String password}); // returns the cashier's name
  Future<void> logout();
  Future<List<MenuItem>> fetchMenuItems();
  Future<Transaction> createTransaction(List<CartLine> lines);
  Future<Transaction> completeTransaction(int id);
  Future<Transaction> cancelTransaction(int id);
  Future<DailySummary> fetchHistory(String date);                             // date as YYYY-MM-DD
}
```

The endpoints, already built and verified on the backend: `POST /login`, `POST /logout`, `GET /menu-items`, `POST /transactions`, `POST /transactions/{id}/complete`, `POST /transactions/{id}/cancel`, `GET /transactions?date=YYYY-MM-DD`. Every one except `/login` needs `Authorization: Bearer <token>`.

- [ ] **Step 1: Write the failing test `test/api_service_test.dart`**

Use `MockClient` from `package:http/testing.dart` — it ships inside `http`, so no new dependency. Build the service as `ApiService(client: MockClient((request) async { ... }))`.

```dart
test('login posts the credentials and keeps the token', () async { ... });
```
asserts the request hit `http://localhost:8000/api/login`, the body decoded to `{'username': 'kasir', 'password': 'kasir123'}`, the call returned `'Kasir Kantin'`, and `service.token` is `'1|abcdef'` — responding with
`{"token":"1|abcdef","user":{"id":1,"name":"Kasir Kantin","username":"kasir"}}`.

```dart
test('every later request carries the bearer token', () async { ... });
```
sets `service.token = '1|abcdef'`, calls `fetchMenuItems()`, asserts `request.headers['Authorization'] == 'Bearer 1|abcdef'`.

```dart
test('a 422 shows the field error, not the aggregated message', () async { ... });
```
responds 422 with
`{"message":"Username atau password salah. (and 1 more error)","errors":{"username":["Username atau password salah."]}}`
and asserts the thrown `ApiException.message` is exactly `'Username atau password salah.'` — the top-level `message` carries an English `(and N more errors)` suffix that must never reach a cashier.

```dart
test('a 422 with several field errors shows all of them', () async { ... });
```
responds 422 with `{"message":"...","errors":{"items":["Stok Mie Ayam tidak cukup: diminta 3, sisa 2.","Stok Es Jeruk tidak cukup: diminta 5, sisa 1."]}}` and asserts both sentences appear in the thrown message.

```dart
test('a 409 on complete surfaces the server sentence and the status code', () async { ... });
```
responds 409 with `{"message":"Stok tidak cukup untuk Mie Ayam. Pembayaran belum bisa diselesaikan.","items":[{"name":"Mie Ayam","requested":3,"available":2}]}` and asserts `message` is the server's sentence and `statusCode` is 409. That wording is copied from `TransactionController::complete`, which builds it with `Arr::join` — it is `Stok tidak cukup untuk <names>.`, not `Stok <name> tidak cukup.` The latter belongs to the 422 from `store()`, which is a different sentence from a different endpoint.

```dart
test('a 429 from the login throttle is said in Indonesian', () async { ... });
```
responds 429 with `{"message":"Too Many Attempts."}` and asserts the thrown message is the project's own Indonesian sentence and contains neither `'Too Many'` nor `'Attempts'`.

```dart
test('a 404 does not show Laravel's model-not-found text', () async { ... });
```
responds 404 with `{"message":"No query results for model [App\\Models\\Transaction] 999."}` and asserts the thrown message contains neither `'App\\Models'` nor `'query results'`.

```dart
test('a 500 points the student at the server log instead of dumping it', () async { ... });
```
responds 500 with `{"message":"Stock update refused for menu item 3.","exception":"RuntimeException","file":"/app/Http/Controllers/TransactionController.php","line":180}` and asserts the thrown message contains `'artisan serve'` and contains neither `'RuntimeException'` nor `'.php'`.

```dart
test('an unreachable server becomes a sentence naming lib/config.dart', () async { ... });
```
makes the mock throw `http.ClientException('Connection refused')`; asserts the `ApiException.message` contains `'config.dart'` and does not contain `'ClientException'`, and that `statusCode` is null. **This is Review Focus 1.**

```dart
test('a 401 says the session ended', () async { ... });
```
responds 401 with `{"message":"Unauthenticated."}` and asserts the message is the app's own Indonesian sentence about logging in again, not `'Unauthenticated.'`.

```dart
test('createTransaction sends only menu_item_id and quantity', () async { ... });
```
asserts the posted body is `{'items':[{'menu_item_id':1,'quantity':2}]}` — no price and no total, because the server computes the money — and that the 201 response parses into a `Transaction`.

```dart
test('logout clears the token even though the server sends no body', () async { ... });
```
responds 204 with an empty body; asserts no throw, and `service.token` is null afterwards.

```dart
test('fetchHistory puts the date in the query string', () async { ... });
```
asserts `request.url.queryParameters['date'] == '2026-11-14'`.

- [ ] **Step 2: Run it and watch it fail**

Run: `/c/src/flutter/bin/flutter test test/api_service_test.dart`
Expected: FAIL — `api_service.dart` does not exist.

- [ ] **Step 3: Implement `api_exception.dart` and `api_service.dart`**

Two private helpers carry every request, so the error handling is written once: `Future<dynamic> _get(String path, {Map<String, String>? query})` and `Future<dynamic> _post(String path, [Map<String, dynamic>? body])`. Each wraps its call in `.timeout(const Duration(seconds: 10))` and catches exactly two things — `http.ClientException` and `TimeoutException` (from `dart:async`) — rethrowing the connection sentence.

**Do not catch `SocketException`, and do not import `dart:io`.** `dart:io` does not exist on the web, so importing it breaks `flutter build web`, which is this project's only verification target. It is not needed: `package:http` wraps a refused or dropped socket in `ClientException` on every platform, so catching `ClientException` covers the dead-server case on Chrome, on Android and on a physical tablet alike.

Both helpers end in one private `dynamic _readBody(http.Response response)` that decides, in this order:

1. status `204`, or a 2xx with an empty body → return `null`.
2. the body is not valid JSON → throw `ApiException('Server mengirim respons yang tidak dikenali (HTTP <code>).', statusCode: code)`.
3. status is 2xx → return the decoded body.
4. status is 401 → throw the session-ended sentence.
5. status is 429 → throw `'Terlalu banyak percobaan. Tunggu satu menit, lalu coba lagi.'` The login route carries `throttle:5,1`, so the sixth wrong password answers `{"message":"Too Many Attempts."}` — English, from the framework, aimed at nobody. A cashier who mistypes a password must not meet it.
6. status is 404 → throw `'Data yang diminta tidak ada di server.'` Laravel's own 404 body names the PHP model class, which is a stack trace in all but name.
7. status is 5xx → throw `'Server sedang bermasalah (HTTP <code>). Cek terminal php artisan serve untuk detailnya.'` With `APP_DEBUG=true` a 500 body carries `exception`, `file`, `line` and `trace`; the cashier gets a readable sentence and the student gets told exactly where the real detail is.
8. the decoded body has an `errors` map → flatten every list inside it, in order, and join with `'\n'`; throw that. **Never read the top-level `message` when `errors` is present.**
9. the decoded body has a `message` string → throw it, with the status code. By this point the only statuses left are the ones this project's own controllers answer with their own Indonesian sentences — chiefly the 409 from `complete` and `cancel` — so passing the server's wording through is right here and wrong above.
10. otherwise → throw `ApiException('Terjadi kesalahan di server (HTTP <code>).', statusCode: code)`.

Rules 5 to 7 sit above rule 9 deliberately: every message Laravel itself generates is English, and every message this project's controllers generate is Indonesian. The status code is what separates them.

Headers: `Accept: application/json` always, `Content-Type: application/json` on posts, and `Authorization: Bearer $token` whenever `token != null`.

`logout()` sets `token = null` in a `finally`, so a failed logout still ends the local session.

- [ ] **Step 4: Run the tests and the analyzer**

Run: `/c/src/flutter/bin/flutter test` then `/c/src/flutter/bin/flutter analyze`
Expected: all pass; "No issues found!"

- [ ] **Step 5: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): add ApiService with readable error messages"
```

---

### Task 4: Login screen and app wiring

**Files:**
- Create: `mobile/lib/viewmodels/auth_view_model.dart`
- Create: `mobile/lib/views/login_view.dart`
- Modify: `mobile/lib/main.dart` (replace the Task 1 placeholder)
- Test: `mobile/test/auth_view_model_test.dart`

**Interfaces:**
- Consumes: `ApiService`, `ApiException` from Task 3.
- Produces:

```dart
class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._api);
  bool get isLoading;
  String? get errorMessage;
  String? get cashierName;          // null when logged out
  bool get isLoggedIn;              // cashierName != null
  Future<void> login(String username, String password);
  Future<void> logout();
}
```

`main.dart` produces the provider tree every later screen reads: a `MultiProvider` above the `MaterialApp`. **This task registers exactly two providers — `Provider<ApiService>` and `ChangeNotifierProvider<AuthViewModel>`.** Task 5 adds `ChangeNotifierProvider<CatalogViewModel>` to the same list when it creates that class; it belongs above the `MaterialApp` rather than on the catalogue screen, so the pushed payment route can reach it to refresh the catalogue.

- [ ] **Step 1: Write the failing test `test/auth_view_model_test.dart`**

Drive it through a `MockClient`-backed `ApiService`, as in Task 3.

```dart
test('a successful login stores the cashier name and flips isLoggedIn', () async { ... });
```
asserts `isLoggedIn` is false before and true after, `cashierName == 'Kasir Kantin'`, `errorMessage` null, and `isLoading` false at the end.

```dart
test('wrong credentials leave the app logged out with a readable message', () async { ... });
```
responds 422 as in Task 3; asserts `isLoggedIn` is false and `errorMessage == 'Username atau password salah.'`.

```dart
test('a second login attempt clears the previous error', () async { ... });
```

```dart
test('logout forgets the cashier even if the request fails', () async { ... });
```
the mock throws `http.ClientException`; asserts `isLoggedIn` is false afterwards.

- [ ] **Step 2: Run it and watch it fail**

Run: `/c/src/flutter/bin/flutter test test/auth_view_model_test.dart`
Expected: FAIL — `auth_view_model.dart` does not exist.

- [ ] **Step 3: Implement `AuthViewModel`**

`login` sets `isLoading = true`, clears `errorMessage`, calls `notifyListeners()`; calls `_api.login(...)`; on success stores the name; on `ApiException` stores `e.message`; always clears `isLoading` and notifies in a `finally`. It refuses re-entry while `isLoading`.

- [ ] **Step 4: Write `views/login_view.dart`**

A centred card, max width around 420, on a tablet-friendly background: the title `Kasir Kantin`, a `TextField` labelled `Username`, a password `TextField` labelled `Password` with `obscureText`, one `FilledButton` labelled `Masuk`, and the error text in red below the button when `errorMessage != null`. While `isLoading`, the button is disabled and shows a `CircularProgressIndicator`. Read the ViewModel with `context.watch<AuthViewModel>()`; call it with `context.read<AuthViewModel>().login(...)`. Put the seeded credentials (`kasir` / `kasir123`) in a small grey hint line under the form — this is teaching material, and the spec publishes them in the README anyway.

- [ ] **Step 5: Write `main.dart`**

`runApp` with the `MultiProvider` from the Interfaces block. `MaterialApp` with `title: 'Kasir Kantin'`, `theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true)`, `debugShowCheckedModeBanner: false`, and `home:` a `Consumer<AuthViewModel>` returning `LoginView()` when logged out. For this task only, the logged-in branch returns `const Scaffold(body: Center(child: Text('Katalog menyusul')))`; **Task 5 replaces that single line with `CatalogView()`.**

- [ ] **Step 6: Verify it runs**

Run: `/c/src/flutter/bin/flutter test`, `/c/src/flutter/bin/flutter analyze`, then `/c/src/flutter/bin/flutter build web --no-tree-shake-icons`
Expected: tests pass; "No issues found!"; the web build completes. (The build is the cheap proof that the widget tree compiles for the Chrome target, without opening a browser.)

- [ ] **Step 7: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): add login screen and provider wiring"
```

---

### Task 5: Catalogue grid, cart bar, and the cart rules

**Files:**
- Create: `mobile/lib/viewmodels/catalog_view_model.dart`
- Create: `mobile/lib/views/catalog_view.dart`
- Create: `mobile/lib/views/widgets/menu_card.dart`
- Create: `mobile/lib/views/widgets/cart_bar.dart`
- Modify: `mobile/lib/main.dart` (register `CatalogViewModel`; swap the placeholder for `CatalogView`)
- Test: `mobile/test/catalog_view_model_test.dart`
- Test: `mobile/test/menu_card_test.dart`

**Interfaces:**
- Consumes: `ApiService`, `MenuItem`, `CartLine`, `Transaction`, `formatRupiah`.
- Produces:

```dart
class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel(this._api);
  bool get isLoading;
  bool get isSubmitting;            // true while POST /transactions is in flight
  String? get errorMessage;
  List<MenuItem> get foods;         // category == 'food',  server order
  List<MenuItem> get drinks;        // category == 'drink', server order
  List<CartLine> get cart;
  int get cartItemCount;            // sum of quantities
  int get cartTotal;                // sum of subtotals
  int quantityOf(MenuItem item);    // 0 when not in the cart
  Future<void> loadMenuItems();     // also clamps the cart, see Step 3
  void addToCart(MenuItem item);
  void increase(CartLine line);
  void decrease(CartLine line);     // removes the line at 0
  void clearCart();
  Future<Transaction?> checkout();  // null on failure, with errorMessage set
  Future<void> finishSale();        // clearCart() then loadMenuItems()
}
```

- [ ] **Step 1: Write the failing test `test/catalog_view_model_test.dart`**

```dart
test('loadMenuItems splits the catalogue into the two tabs', () async { ... });
```
responds with `{"data":[ ...one food, one drink... ]}` and asserts `foods` and `drinks` each hold one item.

```dart
test('a sold-out item cannot enter the cart', () async { ... });
```
`addToCart` an item with `stock: 0`; asserts the cart stays empty.

```dart
test('the quantity stops at the available stock', () async { ... });
```
an item with `stock: 2`: `addToCart` three times; asserts `quantityOf(item) == 2`, `cartItemCount == 2`, and that there is one line only.

```dart
test('increase respects the cap and decrease removes the line at zero', () async { ... });
```

```dart
test('the cart bar numbers are the sum of the lines', () async { ... });
```
two Nasi Goreng at 10000 and one Es Teh Manis at 3000 → `cartItemCount == 3`, `cartTotal == 23000`.

```dart
test('a refresh clamps cart quantities to the server stock and drops sold-out lines', () async { ... });
```
load a catalogue where Nasi Goreng has stock 15 and Es Jeruk stock 5, put 4 of each in the cart, then make the next `GET /menu-items` answer with Nasi Goreng stock 2 and Es Jeruk stock 0, and call `loadMenuItems()`; assert the Nasi Goreng line is now quantity 2, the Es Jeruk line is gone, and `cartTotal == 20000`. **This is Review Focus 4.**

```dart
test('checkout posts the cart and returns the pending transaction', () async { ... });
```
asserts the body is `{'items':[{'menu_item_id':1,'quantity':2}]}` and the returned `Transaction.isPending` is true. The cart is **not** cleared here — the payment screen may still be cancelled, and `finishSale()` is what clears it.

```dart
test('checkout refuses a second call while the first is in flight', () async { ... });
```
hold the mock's first response on a `Completer`, call `checkout()` twice without awaiting the first, and assert the mock was hit exactly once and the second call returned null. **This is Review Focus 2.**

```dart
test('checkout on an empty cart does not call the server', () async { ... });
```
asserts the mock was never hit and `errorMessage` is set.

```dart
test('a server error during checkout leaves the cart intact and sets errorMessage', () async { ... });
```

```dart
test('finishSale empties the cart and reloads the catalogue', () async { ... });
```

```dart
test('a failed catalogue load sets a readable message, and a later success clears it', () async { ... });
```
first answer is a dead server (the mock throws `http.ClientException`): assert `foods` and `drinks` are empty, `isLoading` is false, and `errorMessage` is the service's own sentence naming `config.dart`. Then let the next `GET /menu-items` succeed, call `loadMenuItems()` again, and assert `errorMessage` is back to null and the items arrived. Without this test the `errorMessage`-plus-`Coba lagi` branch of `CatalogView` — the screen a student sees whenever they forget to start `php artisan serve`, which is the single most common way this project fails on a first run — is never exercised.

- [ ] **Step 2: Run it and watch it fail**

Run: `/c/src/flutter/bin/flutter test test/catalog_view_model_test.dart`
Expected: FAIL — `catalog_view_model.dart` does not exist.

- [ ] **Step 3: Implement `CatalogViewModel`**

Keep one private `List<MenuItem> _menuItems` in server order and derive `foods` / `drinks` with `where`. The clamp runs at the end of `loadMenuItems()` in a private `void _syncCartWithStock()`: for each cart line, find the fresh `MenuItem` with the same id, replace `line.menuItem`, clamp `line.quantity` to the new stock, then drop every line whose quantity reached 0 or whose id has vanished from the catalogue. Comment why: the server owns the stock, so the cart follows it rather than the snapshot taken when the item was tapped.

- [ ] **Step 4: Write the failing widget test `test/menu_card_test.dart`**

```dart
testWidgets('a card shows name, price and remaining stock', (tester) async { ... });
```
expects `'Nasi Goreng'`, `'Rp10.000'` and `'Sisa 15'` on screen, and that a tap fires the `onTap` callback.

```dart
testWidgets('a sold-out card says Habis and does not fire onTap', (tester) async { ... });
```
expects `'Habis'` on screen, no `'Sisa 0'`, and that tapping does nothing.

- [ ] **Step 5: Implement `menu_card.dart` and `cart_bar.dart`**

`MenuCard` is a `StatelessWidget` taking `MenuItem item`, `int quantityInCart` and `VoidCallback? onTap` — `onTap` is null when the item is sold out, which is what makes an `InkWell` inert. Sold out renders greyed with the word `Habis`; otherwise `Sisa <stock>`. When `quantityInCart > 0`, show the count in a small badge.

`CartBar` is a `StatelessWidget` taking `int itemCount`, `int total` and `VoidCallback? onTap`: a `Material` strip with `<n> item` on the left, `formatRupiah(total)` in the middle, and a `Lihat Keranjang` affordance on the right. It renders disabled-looking, with `onTap: null`, when `itemCount == 0`.

- [ ] **Step 6: Write `views/catalog_view.dart`**

A `StatefulWidget`, so `initState` can call `context.read<CatalogViewModel>().loadMenuItems()`. A `DefaultTabController` with two tabs, `Makanan` and `Minuman`. `AppBar` title `Kasir Kantin`, with three actions: a refresh `IconButton` calling `loadMenuItems()`, an icon button to `Riwayat` (Task 8), and one to `Keluar` calling `AuthViewModel.logout()`. The refresh button is load-bearing, not decoration: it is the only way to see a stock change made outside the app, and reloading the browser page instead would drop the in-memory token and log the cashier out. Body: a `TabBarView` of two `GridView.builder`s using `SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, childAspectRatio: 0.95, ...)`, so a tablet shows the spec's 3–4 columns and a narrow Chrome window still works. `bottomNavigationBar: CartBar(...)`; tapping it pushes `CartView` (Task 6). While `isLoading` and the list is empty, a centred `CircularProgressIndicator`; when `errorMessage != null` and the list is empty, the message plus a `Coba lagi` button.

A failure with items **already on screen** must not be silent. Show the message in a `SnackBar` instead, because the grid still holds readable data and replacing it with an error would throw away a working catalogue. Without this, the cashier taps the refresh button against a dead server, sees nothing change at all, and goes on selling against stock the app can no longer confirm — the one outcome the refresh button exists to prevent.

Also register `ChangeNotifierProvider<CatalogViewModel>` in `main.dart` and replace Task 4's `'Katalog menyusul'` placeholder with `const CatalogView()`.

- [ ] **Step 7: Run everything**

Run: `/c/src/flutter/bin/flutter test`, `/c/src/flutter/bin/flutter analyze`, `/c/src/flutter/bin/flutter build web --no-tree-shake-icons`
Expected: all pass; "No issues found!"; build completes.

- [ ] **Step 8: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): add catalogue grid, cart bar and stock-capped cart"
```

---

### Task 6: Cart screen

**Files:**
- Create: `mobile/lib/views/cart_view.dart`
- Test: none of its own — the rules it drives are already pinned by Task 5's ViewModel tests.

**Interfaces:**
- Consumes: `CatalogViewModel` (`cart`, `cartTotal`, `increase`, `decrease`, `isSubmitting`, `checkout`), `formatRupiah`, and `PaymentView` from Task 7.
- Produces: nothing other tasks consume.

- [ ] **Step 1: Write `views/cart_view.dart`**

`AppBar` title `Keranjang`, with the normal back arrow — leaving the cart screen is always allowed, unlike the payment screen. Body: a `ListView` of the cart lines, each row showing the name, `formatRupiah(price)` × quantity, the line subtotal, and a stepper of two icon buttons (`remove` / `add`) around the quantity. The `add` button is disabled when `quantity >= menuItem.stock`, so the cap is visible rather than merely enforced. An empty cart shows `Keranjang masih kosong.`

Bottom: a `SafeArea` strip with `Total` and `formatRupiah(cartTotal)` in a large face, plus a full-width `FilledButton` labelled `Bayar`. It is disabled when the cart is empty or `isSubmitting` is true, and shows a spinner while submitting — this is the Review Focus 2 guard made visible.

`Bayar` calls `await context.read<CatalogViewModel>().checkout()`. On a non-null `Transaction`, `Navigator.pushReplacement` to `PaymentView(transaction: tx)` — `pushReplacement`, so the payment screen has no back arrow to the cart, as the spec requires. On null, show the `errorMessage` in a `SnackBar`.

- [ ] **Step 2: Run everything**

Run: `/c/src/flutter/bin/flutter test`, `/c/src/flutter/bin/flutter analyze`, `/c/src/flutter/bin/flutter build web --no-tree-shake-icons`
Expected: all pass; "No issues found!"; build completes. (Task 7 creates `PaymentView`; until then this task navigates to a one-line placeholder widget declared inside `cart_view.dart`, which Task 7 replaces.)

- [ ] **Step 3: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): add cart screen with stock-capped steppers"
```

---

### Task 7: Dummy QR asset and the payment screen

**Files:**
- Create: `mobile/assets/qr_dummy.png`
- Modify: `mobile/pubspec.yaml` (declare the asset — the directory is no longer empty)
- Create: `mobile/lib/viewmodels/payment_view_model.dart`
- Create: `mobile/lib/views/payment_view.dart`
- Modify: `mobile/lib/views/cart_view.dart` (navigate to the real `PaymentView`)
- Test: `mobile/test/payment_view_model_test.dart`

**Interfaces:**
- Consumes: `ApiService`, `Transaction`, `CatalogViewModel.finishSale`, `formatRupiah`.
- Produces:

```dart
class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(this._api, this.transaction);
  Transaction transaction;          // replaced by the server's answer on success
  bool get isSubmitting;
  String? get errorMessage;
  int? get errorStatusCode;         // the server's status, or null if it never answered
  Future<bool> complete();          // true when the sale is now paid
  Future<bool> cancel();            // true when the sale is now failed
}
```

- [ ] **Step 1: Generate the placeholder QR image**

It must be a real PNG bundled as a Flutter asset, because the spec's plan is that a teacher later drops the canteen's actual QRIS image in its place. Draw it with Windows' own imaging library — no new dependency and no download:

```powershell
Add-Type -AssemblyName System.Drawing
# 29x29 modules at 10 px = 290x290, black on white:
#  - a one-module white quiet border
#  - three 7x7 finder patterns (filled square, white ring, 3x3 core) at
#    top-left, top-right and bottom-left
#  - the remaining modules filled from a fixed seed, so the file is reproducible
#  - nothing is encoded: this is deliberately not a scannable code
# Save to D:\Projects\ecomm\mobile\assets\qr_dummy.png
# with [System.Drawing.Imaging.ImageFormat]::Png
```

Write the generator as a throwaway script in the session scratchpad, not in the repo: the committed artefact is the PNG, and a generator left in `mobile/` would be one more file a student has to learn to ignore.

Verify: the file exists, is larger than 1 KB, and `[System.Drawing.Image]::FromFile(...)` reports 290×290.

- [ ] **Step 2: Declare the asset in `pubspec.yaml`**

```yaml
  assets:
    - assets/qr_dummy.png
```

- [ ] **Step 3: Write the failing test `test/payment_view_model_test.dart`**

```dart
test('complete turns the sale into a paid transaction', () async { ... });
```
the mock answers `POST /transactions/8/complete` with a `paid` transaction carrying a `paid_at`; asserts `complete()` returned true, `transaction.isPending` is false, and `errorMessage` is null.

```dart
test('a 409 for short stock keeps the sale pending and shows the server sentence', () async { ... });
```
the mock answers 409 with `{"message":"Stok tidak cukup untuk Mie Ayam. Pembayaran belum bisa diselesaikan.","items":[...]}` — the exact wording `TransactionController::complete` builds with `Arr::join`; asserts `complete()` returned false, `transaction.isPending` is **still true**, and `errorMessage` is exactly the server's sentence. **This is Review Focus 3.**

```dart
test('cancel turns the sale into a failed transaction', () async { ... });
```
asserts `cancel()` returned true and `transaction.status == 'failed'`.

```dart
test('cancel still works after a failed complete', () async { ... });
```
a 409 on complete, then a successful cancel — Review Focus 3's escape hatch.

```dart
test('complete refuses a second call while the first is in flight', () async { ... });
```
a `Completer`-held response, two un-awaited calls, the mock hit once. **Review Focus 2.**

```dart
test('cancel is refused while a complete is in flight, and the reverse', () async { ... });
```
one `isSubmitting` flag guards both buttons, because they sit side by side.

```dart
test('an unreachable server during complete leaves the sale pending with a readable message', () async { ... });
```

```dart
test('a connection failure is not reported as a stock conflict', () async { ... });
```
the mock throws `http.ClientException`; asserts `complete()` returned false, `errorMessage` is the connection sentence naming `config.dart`, and **`errorStatusCode` is null** — the server never answered, so there is no status to report. Then run the 409 case and assert `errorStatusCode` is 409. Both halves matter: a field hardcoded either way passes one of them alone.

```dart
test('a second attempt clears the previous failure on the same screen', () async { ... });
```
on one `PaymentViewModel`, fail `complete()` with a 409, then let the next attempt fail with a connection error, and assert `errorStatusCode` is null the second time. The two halves of the test above use fresh view models, so nothing yet pins the reset — and a stale 409 left over from an earlier attempt is exactly how a cashier ends up reading the wrong explanation for the failure in front of them.

- [ ] **Step 4: Run it and watch it fail**

Run: `/c/src/flutter/bin/flutter test test/payment_view_model_test.dart`
Expected: FAIL — `payment_view_model.dart` does not exist.

- [ ] **Step 5: Implement `PaymentViewModel`**

Both methods share one shape: refuse re-entry when `isSubmitting`, set the flag, notify, call the service, replace `transaction` with the server's answer on success, store `e.message` on `ApiException`, then clear the flag and notify in a `finally`.

- [ ] **Step 6: Write `views/payment_view.dart`**

A `StatefulWidget` taking `Transaction transaction`, wrapping its body in a `ChangeNotifierProvider` that builds `PaymentViewModel(context.read<ApiService>(), transaction)`.

Layout, per spec §6.4: `AppBar` title `Pembayaran`, with **`automaticallyImplyLeading: false`** and no back button — Selesai and Batal are the only ways out. A centre column holding the total in a very large face via `formatRupiah`, the caption `Minta siswa scan QR berikut`, `Image.asset('assets/qr_dummy.png', width: 280)`, and a small grey line `QR contoh — nominal tidak ikut di dalam QR.` Below that, two wide buttons side by side: a `FilledButton` `Selesai` and an `OutlinedButton` `Batal`. Both are disabled while `isSubmitting`, and the one that was pressed shows a spinner.

Wrap the whole screen in a `PopScope(canPop: false)`, so the browser or Android back gesture cannot walk away from a pending sale.

`Selesai`: on true, call `context.read<CatalogViewModel>().finishSale()` and `Navigator.pop()` back to the catalogue, then show a `SnackBar` reading `Transaksi selesai.`

On false, `showDialog` with **one fixed title, `Transaksi belum selesai`**, the `errorMessage` as content, and one `Tutup` button. The title must not name a cause, because the dialog cannot know it: `complete()` fails for a short stock, a switched-off server, a throttle, and — via `notPendingResponse` — a sale the server already completed under a timed-out request. All the message bodies say which, in Indonesian, already. A title that guesses will eventually sit above a body contradicting it, and in material students copy that is worse than a plain title.

Guard the content against null. `complete()` also returns false when the in-flight guard refuses a re-entrant press, and in that case there is no message: read `errorMessage` into a local, return early if it is null, and show the local. Two fingers landing on Selesai and Batal in the same pointer packet reach this path before the disabled state renders, which is exactly the double press the side-by-side layout invites.

Refresh the catalogue with `context.read<CatalogViewModel>().loadMenuItems()` when `errorStatusCode == 409`, and only then. Both of the server's 409s mean the stock numbers on screen may be stale — one says another order took the stock, the other says this very sale already went through — so both deserve a refresh. There is nothing to re-fetch from a server that never answered.

Either way, stay on the payment screen; the transaction is still `pending` and the cashier can still press Batal.

`Batal`: on true, clear the cart via `finishSale()` and pop, with a `SnackBar` reading `Transaksi dibatalkan.` On false, a `SnackBar` carrying the message.

Finally, point `cart_view.dart` at the real `PaymentView`.

- [ ] **Step 7: Run everything**

Run: `/c/src/flutter/bin/flutter test`, `/c/src/flutter/bin/flutter analyze`, `/c/src/flutter/bin/flutter build web --no-tree-shake-icons`
Expected: all pass; "No issues found!"; the build completes, the asset now being resolvable.

- [ ] **Step 8: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): add payment screen with dummy QR and stock-conflict dialog"
```

---

### Task 8: History screen

**Files:**
- Create: `mobile/lib/viewmodels/history_view_model.dart`
- Create: `mobile/lib/views/history_view.dart`
- Create: `mobile/lib/views/widgets/transaction_detail_sheet.dart`
- Test: `mobile/test/history_view_model_test.dart`

**Interfaces:**
- Consumes: `ApiService`, `DailySummary`, `Transaction`, `formatRupiah`, `formatDateParam`, `formatDateIndonesian`, `formatTime`.
- Produces:

```dart
class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel(this._api);
  DateTime get selectedDate;        // date only, starts at today
  String get dateParam;             // formatDateParam(selectedDate)
  String get dateLabel;             // formatDateIndonesian(selectedDate)
  bool get isLoading;
  String? get errorMessage;
  DailySummary? get summary;
  Future<void> load();
  Future<void> previousDay();       // moves the date, then load()
  Future<void> nextDay();
}
```

- [ ] **Step 1: Write the failing test `test/history_view_model_test.dart`**

```dart
test('load asks for today and keeps the summary', () async { ... });
```
asserts the request's `date` query equals `formatDateParam(DateTime.now())` and `summary!.totalIncome == 92000`.

```dart
test('a day with no sales is zeros and an empty list, not an error', () async { ... });
```
responds `{"data":{"date":"2026-11-20","total_income":0,"transaction_count":0,"transactions":[]}}`; asserts `errorMessage` is null, `summary!.transactionCount == 0`, and `summary!.transactions` is empty. **This is Review Focus 5.**

```dart
test('previousDay and nextDay move one day and refetch', () async { ... });
```
asserts the second request's `date` is the day before the first, and that `dateParam` tracks it.

```dart
test('a future date is allowed and simply comes back empty', () async { ... });
```

```dart
test('an unreachable server sets a readable message and keeps the old summary', () async { ... });
```

```dart
test('a response that arrives after the date moved on is discarded', () async { ... });
```
hold the first request's response on a `Completer<http.Response>`; call `load()` without awaiting it; `await previousDay()`, answering that one immediately with the empty day; then complete the held response with the 92000 day. Assert `summary!.totalIncome` is 0 and `dateParam` is still the previous day — the superseded answer must not paint the screen. Every other test in this list awaits its calls in sequence, so no response ever arrives out of order and nothing else can catch a broken guard. Without this, deleting the `requestedDate` comparison leaves the whole suite green while a cashier tapping the arrow twice quickly reads one day's income under another day's date.

```dart
test('a failure that arrives after the date moved on is discarded too', () async { ... });
```
the same shape, but the held first request fails instead of succeeding: complete it by throwing `http.ClientException`. Assert `errorMessage` is still null and the second day's summary is still on screen. The guard lives in three places — the success path, the `ApiException` path and the `finally` — and the test above only exercises two of them, so without this one the error branch can be deleted with the suite still green. The symptom it prevents is a cashier moving to a working day and being told the server is unreachable, because a request for a day they have already left failed after they left it.

- [ ] **Step 2: Run it and watch it fail**

Run: `/c/src/flutter/bin/flutter test test/history_view_model_test.dart`
Expected: FAIL — `history_view_model.dart` does not exist.

- [ ] **Step 3: Implement `HistoryViewModel`**

`selectedDate` is normalised to a date with no time (`DateTime(y, m, d)`), so the arrows cannot drift. The response is wrapped by Laravel in `data`, so read `body['data']`.

- [ ] **Step 4: Write `views/history_view.dart`**

Per spec §6.5. `AppBar` title `Riwayat`. A `StatefulWidget` whose `initState` calls `load()`, wrapped in its own `ChangeNotifierProvider<HistoryViewModel>`.

A top row: a left `IconButton` (`chevron_left`), the `dateLabel` centred, a right `IconButton` (`chevron_right`). Below it a summary card with two figures side by side: `Total Pemasukan` → `formatRupiah(summary.totalIncome)`, and `Jumlah Transaksi` → `<n> transaksi`. Under that, a `ListView` of the day's sales, newest first exactly as the server sent them — each row showing `#<id padded to 4 digits>` and `formatTime(paidAt.toLocal())` on the left and `formatRupiah(total)` on the right, matching the approved riwayat mockup (`#0037  13:42`). Tapping a row opens `showModalBottomSheet` with `TransactionDetailSheet(transaction: tx)`.

Empty state: `Belum ada transaksi berhasil pada tanggal ini.` Error state: the message plus a `Coba lagi` button. Both arrows stay enabled throughout.

- [ ] **Step 5: Write `views/widgets/transaction_detail_sheet.dart`**

A `StatelessWidget` taking one `Transaction`: the id and time as a header, then one row per `TransactionItem` with the name, `<qty> × formatRupiah(price)` and the subtotal, then a `Total` row. This is spec §9.6 — the project's nested-JSON, one-to-many teaching example.

The header's `#0037  13:42` form is the same one the list row uses, so it lives in one place: add `String formatTransactionTitle(Transaction tx)` to `lib/format.dart` and call it from both. Writing it twice means writing the `paidAt!` safety comment twice too, and two copies of a reason are two chances for one of them to stop being true. Give it a test alongside the other format tests.

- [ ] **Step 6: Run everything**

Run: `/c/src/flutter/bin/flutter test`, `/c/src/flutter/bin/flutter analyze`, `/c/src/flutter/bin/flutter build web --no-tree-shake-icons`
Expected: all pass; "No issues found!"; build completes.

- [ ] **Step 7: Commit**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "feat(mobile): add history screen with date arrows and detail sheet"
```

---

### Task 9: Live front-end-to-back-end verification in Chrome

The whole point of the project is that the FE↔BE path actually works. Every test so far used a mock HTTP client, so none of them has touched Laravel or MySQL. This task is the first time the two halves meet, and it is a manual-evidence task: record what was observed, not what was expected.

**Files:**
- Modify: none expected. Any defect found here is fixed in the file that owns it, with a test added alongside.

- [ ] **Step 1: Confirm the database is in its seeded state**

```bash
"C:/xampp/mysql/bin/mysql.exe" -u root ecomm -e "SELECT COUNT(*) AS menus FROM menu_items; SELECT name, stock FROM menu_items WHERE name='Nasi Goreng'; SELECT COUNT(*) AS trx FROM transactions;"
```
Expected: 22 menus, Nasi Goreng stock 15, 7 transactions. If it differs, note the actual state first — the owner's seeded data was verified against the spec and must not be silently replaced — then reseed with `C:\xampp\php\php.exe artisan db:seed` from `backend/`.

- [ ] **Step 2: Start the backend**

Run `C:\xampp\php\php.exe artisan serve` from `backend/` in the background, and confirm `http://localhost:8000/up` answers.

- [ ] **Step 3: Start the Flutter app in Chrome**

Run `/c/src/flutter/bin/flutter run -d chrome --web-port=5173` from `mobile/` in the background, and wait for the "running at" line.

- [ ] **Step 4: Walk the whole cashier flow, recording each observation**

1. Log in as `kasir` / `kasir123`; the catalogue appears, with 22 items across the two tabs.
2. Add 2 × Nasi Goreng and 1 × Es Teh Manis; the cart bar reads `3 item` and `Rp23.000`.
3. Open the cart and press `Bayar`; the payment screen shows `Rp23.000` and the QR image, and has no back button.
4. Press `Selesai`; the app returns to the catalogue and Nasi Goreng now reads `Sisa 13`.
5. Confirm in MySQL: `SELECT stock FROM menu_items WHERE name='Nasi Goreng'` is 13, and the newest `transactions` row is `paid` with a `paid_at`.
6. Make a second sale and press `Batal` instead; that row is `failed`, its `paid_at` is null, and stock is unchanged at 13.
7. Open `Riwayat`; today's total and count include the paid sale and exclude the cancelled one, and the cancelled id is absent from the list. Tap a row and see its items.
8. Walk one day back and one day forward with the arrows; the seeded sample days show data, and a future date shows the empty state with `Rp0`.
9. Set one menu item's stock to 0 directly in MySQL, press the AppBar refresh button, and confirm the card reads `Habis` and cannot be tapped. Put the stock back afterwards and refresh again.
10. Stop the backend, press the refresh button, and confirm the app shows the readable Indonesian sentence naming `config.dart` — not a raw browser error. Restart the backend.
11. Press `Keluar`, then walk the flow again from the login screen.

- [ ] **Step 5: Record the evidence**

Write the observed values — stock before and after, transaction ids and statuses, the history totals — into the ledger. If any step disagrees with its expectation, fix the owning file, add the test that would have caught it, and rerun the step.

- [ ] **Step 6: Restore the database and stop the servers**

Put back any value changed by hand in Step 4, stop both background processes, and confirm no stray `php -S`, `artisan serve` or `flutter` process is left listening.

- [ ] **Step 7: Commit (only if Step 5 required a fix)**

```bash
cd /d/Projects/ecomm
git add mobile
git commit -m "fix(mobile): <what the live run exposed>"
```

---

### Task 10: README — the Flutter half and the one-request flow diagram

The spec calls the README part of the deliverable, not a courtesy, and names the flow diagram "jantung nilai ajar proyek". The README already documents the backend; this task adds the front end and the diagram that ties the two halves together.

**Files:**
- Modify: `README.md`

- [ ] **Step 1: Add the Flutter setup steps**

Extend the existing setup section with, in order: install Flutter; `cd mobile`; `flutter pub get`; where `baseUrl` lives and the three values from Task 1's table; `flutter run -d chrome` as the quickest proof; and the note that Android additionally needs a JDK and the Android SDK, which are deliberately not installed yet. Keep the existing warning that the project's PHP is XAMPP's 8.2.12 and that the `php` on `PATH` has no openssl — it is the trap that eats a student's first hour.

- [ ] **Step 2: Add the `mobile/lib` folder map**

One line per folder and per file, saying what it is responsible for and, for the four layers, what it is forbidden to contain: no HTTP outside `services/`, no business rules in `views/`, no URL outside `config.dart`.

- [ ] **Step 3: Write the one-request flow diagram**

Trace the press of `Bayar` all the way down and all the way back, as a fenced ASCII diagram — fenced ASCII so it renders in any editor, on GitHub, and in a projector-sized terminal, with no renderer to install. Every box must name a real file and the real method inside it, so a student can follow the whole path with Ctrl+click:

`CartView` (`Bayar` pressed) → `CatalogViewModel.checkout()` → `ApiService.createTransaction()` → `POST /api/transactions` with the JSON body → `routes/api.php` → `auth:sanctum` → `StoreTransactionRequest` → `TransactionController@store` → the `MenuItem` / `Transaction` / `TransactionItem` models → MySQL `INSERT` inside `DB::transaction` → `TransactionResource` → the `201` JSON → `Transaction.fromJson` → `CatalogViewModel` → `notifyListeners()` → `provider` rebuilds → `PaymentView` draws the QR.

Annotate the three places a student most often gets lost: where the token is attached, where the server — not the app — computes the money, and where `notifyListeners()` is what makes the screen change.

- [ ] **Step 4: Add the second, shorter trace for `Selesai`**

Same style, down to the `UPDATE` on `menu_items` inside the locked `DB::transaction` in `TransactionController@complete`, and back as the `paid` transaction. This is where the project's one real business rule lives, so it gets its own picture.

- [ ] **Step 5: Add the remaining notes**

The seeded cashier credentials (already present — check they are still right); the note that the stock numbers in the spec are current stock while the sample transactions are historical records that do not decrement it again; the step "replace `mobile/assets/qr_dummy.png` with the canteen's real QRIS image"; and that a logged-in session lives in memory only, so a page reload means logging in again.

- [ ] **Step 6: Verify every path and name the README mentions actually exists**

Walk the README's file and class names against the tree and fix any that drifted. A diagram that does not match the code is worse than no diagram, because the spec's definition of done is that a student can follow it with Ctrl+click.

- [ ] **Step 7: Commit**

```bash
cd /d/Projects/ecomm
git add README.md
git commit -m "docs: document the Flutter layers and the full request flow"
```
