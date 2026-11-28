# Task 12 report (Steps 1, 2, 3, 5; Step 4 left to the controller)

**Status:** DONE_WITH_CONCERNS

**Commit:** `55745e9` docs: record the skin, tablet layout and photo changes

No `artisan migrate` or `db:seed` was run, and no command was pointed at `ecomm`. Nothing was pushed or merged. Git config was not written. This report is uncommitted.

## Concerns (read before Step 4)

### 1. CRITICAL: photo files are served without a CORS header under `artisan serve`

Read-only GETs against the server already listening on 127.0.0.1:8000 (its command line is this repo's `artisan serve` router, `vendor/laravel/framework/.../resources/server.php`):

```
$ curl -D - -o /dev/null -H "Origin: http://localhost:5173" http://127.0.0.1:8000/images/menu/nasi-goreng.jpg
HTTP/1.1 200 OK
Host: 127.0.0.1:8000
Content-Type: image/jpeg
Content-Length: 34566
(no Access-Control-Allow-Origin)

$ curl ... http://127.0.0.1:8000/images/menu/x.jpg
HTTP/1.1 404 Not Found
Access-Control-Allow-Origin: *

$ curl ... http://127.0.0.1:8000/api/menu-items
HTTP/1.1 401 Unauthorized
Access-Control-Allow-Origin: *
```

Cause: Laravel's `server.php` does `return false` when the file exists in `public/`, so PHP's built-in server sends it and no Laravel middleware (`HandleCors`) runs. `'images/*'` in `config/cors.php` therefore only affects requests for files that do NOT exist. `CorsTest` requests a missing file (`x.jpg`), so it passes while real photos get no header.

Expected effect (inferred, not observed in a browser): Flutter web fetches image bytes over XHR/fetch, so from origin `:5173` every photo fails and every card shows the placeholder. That breaks spec §5.4 and Step 4's "photos load with no CORS errors".

Not fixed: outside this task's scope. Options, none tried:
- `backend/server.php` (ServeCommand uses it when present) that reads `/images/menu/*` itself and sends the header. Headers set before `return false` are probably not kept, so it likely has to output the file.
- Serve the photos through a Laravel route from a location outside the direct static path.
- Flutter side: `Image.network(..., webHtmlElementStrategy: WebHtmlElementStrategy.fallback)`, which needs no CORS header but departs from the spec's stated mechanism.
- Apache would need its own header rule (`.htaccess`); it also serves static files without Laravel.

The README does not claim CORS works: it describes the `image_url` flow and the placeholder on failure. It may need a sentence once the fix is chosen.

### 2. Trademark grep is not empty (one seeder comment)

`MenuItemSeeder.php:39` contains the word "Yakult" in a comment. No item name, photo or UI string is affected. The plan expects this grep to be empty apart from the migration's key. Not changed (Task 3's file, outside this task's list); rewording that comment fixes it.

### 3. Smaller notes

- Spec §6.4 and the README now state the ruled behaviour that a 409 on expiry or Coba lagi empties the cart, including after a lost cancel response. The new spec §6.3 says the cart stays intact and does not mention this exception. The ledger marks it for the owner.
- New spec §6.5 describes a remaining window (clock reaching zero while a request is in flight). In the code `_submit` stops the clock before the await, so a button request cannot be overtaken by the clock. The new spec was only changed at its Status line.
- Parent spec text outside the four sections is still old: §6.2's no-photo decision is superseded by the new note, but §13 item 6 still says "Tanpa foto menu", and §2 / §11 still speak of a cart screen flow.
- README `GET /menu-items` example: `image_url` values were added by hand (the text says so); they are not from a live capture. JSON slashes are shown unescaped.
- Backend count is 81, equal to the ledger's baseline at d051070 (which already includes Tasks 1-3).
- The README commands stay XAMPP, as instructed; verification here used Laragon PHP.

## Step 1: sweep test

`mobile/test/layout_sweep_test.dart`, 12 tests. Widths 1024, 1100, 1280, 1440, 1920 x heights 640, 800: catalogue (22 items, long names, sold-out and low-stock items, failed and missing photos), 3-line order, both grids scrolled to the end, Riwayat with 12 sales and one chosen (22 lines, large totals), payment page, and the expired payment page with Coba lagi and a SnackBar. At 1023 x 640/800: narrow message. `takeException()` is null after each.

It passed on the first run; no widget was changed. Sensitivity check: temporarily setting the grid's `childAspectRatio` to 2.5 made all 10 size tests fail ("A RenderFlex overflowed by 1.5 pixels on the bottom."); reverted with `git checkout`.

## Step 2: docs

- Parent spec §6.2, §6.4, §6.5, §7 rewritten to match the code, each with a revision note dated 28 November 2026.
- New spec Status -> disetujui.
- README: "After pulling" now says `migrate`, not `migrate:fresh` (kept the old-database exception, with a check command, and a warning against re-seeding); new sections for menu photos (with `FOTO-SUMBER.md`), the screens and the countdown; code map, test counts (220 tests, 17 files), both traces, Ubah pesanan table, order lock, Back on Riwayat, `image_url`, sold-out wording, square QR crop. XAMPP setup steps unchanged.

## Step 3: actual output

Flutter from `mobile/` with TEMP/TMP = `D:\Projects\ecomm\.scratch\tmp`. `analyze` and `test` were rerun after `dart format` touched the new test file; the output below is from that last run.

```
$ flutter analyze
Analyzing mobile...
No issues found! (ran in 4.5s)
```

```
$ flutter test
00:53 +217: .../payment_view_test.dart: resizing the window does not restart the clock
00:53 +218: .../payment_view_test.dart: the countdown, Coba lagi and the buttons are all on screen at 1280x800
00:54 +219: .../payment_view_test.dart: the countdown, Coba lagi and the buttons are all on screen at 1024x640
00:54 +220: All tests passed!

$ flutter test test/layout_sweep_test.dart
00:13 +12: All tests passed!
```

```
$ flutter build web
Compiling lib\main.dart for the Web...
Wasm dry run succeeded. Consider building and testing your application with the `--wasm` flag. See docs for more info: https://docs.flutter.dev/platform-integration/web/wasm
Use --no-wasm-dry-run to disable these warnings.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 1836 bytes (99.9% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Compiling lib\main.dart for the Web...                            100.8s
√ Built build\web
exit=0
```

```
$ C:/laragon/bin/php/php-8.3.37-Win32-vs16-x64/php.exe artisan test      (phpunit.xml: DB_DATABASE=ecomm_test)
  ✓ no trademark names are seeded
  ✓ every seeded image file exists and is small
  ✓ every photo is attributed
  ✓ no orphan photo files
   PASS  Tests\Feature\TransactionHistoryTest
  ...
  ✓ the two sides of midnight do not leak into each others totals

  Tests:    81 passed (467 assertions)
  Duration: 19.51s
exit=0
```

```
$ grep -rn "dart:io" mobile/lib mobile/test
(no output; exit=1)
```

```
$ git diff main -- mobile/pubspec.yaml          (main = ca7f885)
(no output)
$ git diff --stat ca7f885 -- mobile/pubspec.yaml mobile/pubspec.lock
(no output)
```

```
$ grep -rniE "yakult|aqua|ultra milk|indomilk" backend/database/seeders backend/public mobile/lib
backend/database/seeders/MenuItemSeeder.php:39:            // New clones never see "Yakult" — that trademark name only ever
```

For reference, `backend/database/migrations` matches only in `2026_11_18_100001_fill_menu_item_images_and_rename_yakult.php` (the key, the rename in `up`/`down`, and comments).

## Self-review

- README checked against `mobile/lib`: every file in the code map exists and every file under `lib/` is listed; no deleted file or class name remains.
- Behaviour statements were checked against `home_view.dart`, `payment_view.dart`, `payment_view_model.dart`, `catalog_view_model.dart`, `app_shell.dart` and the history widgets.
- CRLF line endings of the edited docs preserved.

## Fix report, round 1 of 5

**Status:** DONE. Commit `6206c69` docs: correct the re-seed warning and stale spec wording. Made on top of `dbd2346`; nothing from it was reverted.

- README re-seed warning (important): checked against `DatabaseSeeder` (calls `CashierSeeder` first), `CashierSeeder` (`User::create` with username `kasir`) and the users migration (`username` unique). `db:seed` on a filled database stops with a duplicate-key error before `MenuItemSeeder` runs. The text now says so, and names the two ways the menu is duplicated: `--class=MenuItemSeeder`, or `db:seed` after the `kasir` account is gone. Established by reading the code; no seed was run.
- README: only the working screen shows the narrow-window message; login has none and payment stacks.
- Parent spec §6.4, exits: rewritten to list the buttons, the countdown and Coba lagi, 401, and 409, with 401 noted as the case that can leave a pending row. Checked against `payment_view.dart`.
- Parent spec §6.4, 409 bullet: scoped to the clock's cancel and Coba lagi; 409 on Selesai shows a dialog and stays.
- Parent spec §11 and §13 item 6: dated revision / "Dicabut" notes added; original text kept.

The new 2026-11-18 spec was not touched. No migrate or seed. Tests and build were not rerun (docs only).

Verification: `git diff` of both files reviewed; CRLF preserved.

```
$ grep -rn "dart:io" mobile/lib mobile/test
(no output; exit=1)
$ grep -rniE "yakult|aqua|ultra milk|indomilk" backend/database/seeders backend/public mobile/lib
(no output; exit=1)
```

Concerns 1 (CORS) and 2 (seeder comment) above are handled by `dbd2346`; the grep is now empty. The CORS fix itself was not re-verified in this round.
