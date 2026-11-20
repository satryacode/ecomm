# Kantin POS: Skin, Tata Letak Tablet, Foto Menu — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the teal Material look with the Brightpos-style skin, collapse catalogue + cart into one three-column tablet screen, show Commons-licensed menu photos served by the API, and give the QRIS page a 60-second countdown that cancels the sale.

**Architecture:** Backend adds a nullable `menu_items.image` column, serves `image_url` built from the incoming request host, widens CORS to `images/*`, and ships photos in `backend/public/images/menu/`. Mobile gets one theme file holding the palette, an `AppShell` (sidebar / content / right panel) hosting catalogue-or-history, an always-visible `OrderPanel` replacing `CartView`, and a countdown inside `PaymentViewModel`. Payment stays a pushed full page, so `push`/`pop` navigation is untouched.

**Tech Stack:** Laravel 12 (PHP 8.2 from `C:/xampp/php/php.exe`), PHPUnit against `ecomm_test`; Flutter 3.50 / Dart 3.14, `material_ui`, `provider`, `http`; Wikimedia Commons for photos.

**Spec:** `docs/superpowers/specs/2026-11-18-kantin-pos-skin-foto-design.md` (amends `2026-11-14-kantin-pos-design.md`). Section numbers below (§) refer to the new spec.

## Global Constraints

- Exactly four Flutter dependencies: `flutter`, `material_ui`, `provider`, `http`. No icon/theme/QR/image packages, and no new dev dependencies (use `testWidgets` + `tester.pump(Duration)` for time, not `fake_async`).
- Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`. `dart:io` appears nowhere under `mobile/lib` or `mobile/test`.
- Only `http.ClientException` and `TimeoutException` are caught (already inside `ApiService`; do not add catches).
- Every user-visible string is Indonesian. Money is whole rupiah via `formatRupiah`.
- Photos reach Flutter only as `image_url` from the API; the app never builds a URL and never bundles a menu photo as an asset (§4.5, §5.4).
- Palette (§7.3): accent `#C6F24E`, on-accent `#16200C`, sidebar `#0F1511`, page `#EEF1EC`, card `#FFFFFF`, text `#121712`, secondary text `#6B7A66`, warning `#B8701C`, danger `#A4544F`. Radii 12–14 (cards), 10 (controls). Soft thin shadows.
- Reference size 1280×800; minimum supported width 1024 logical px; below it show one message, do not re-layout (§7.4).
- Run PHP as `C:/xampp/php/php.exe`. Backend tests hit `ecomm_test` only. **Never run `migrate:fresh` or `db:seed` against `ecomm`** (§8.8); only Task 12 runs `php artisan migrate` there.
- Stay on branch `feat/kantin-backend`; do not merge.
- Plan-level decision not in the spec: low stock means `stock <= 5` (constant `lowStockThreshold` in `menu_card.dart`), shown in warning color.

## Review Focus

Failure modes the spec implies but no spec section pins; each gets a test in the owning task.

1. **Photo URL 404s or the network is down** → the card keeps its exact size, shows the no-photo placeholder, stays tappable (Task 4, 5).
2. **Long item name or 3-column grid at 1024 px** → no `RenderFlex overflowed` (Task 5, 12).
3. **Cart with 20+ lines** → the lines scroll inside the panel; total and Bayar stay visible (Task 6).
4. **Expiry cancel answers 401** → session ends (same as other buttons), cashier is not left on "Coba lagi" with a dead token (Task 11).
5. **Window shrunk below 1024 then restored** → message appears, then the same cart/selection is back, nothing lost (Task 6).

---

### Task 1: Image column, `image_url`, and CORS for `/images/*`

**Files:**
- Create: `backend/database/migrations/2026_11_18_100000_add_image_to_menu_items_table.php`
- Modify: `backend/app/Models/MenuItem.php`, `backend/app/Http/Resources/MenuItemResource.php`, `backend/config/cors.php`
- Test: `backend/tests/Feature/MenuItemTest.php`, `backend/tests/Feature/SchemaTest.php`, `backend/tests/Feature/CorsTest.php` (new)

**Interfaces:**
- Produces: `menu_items.image` (`string`, nullable); `MenuItem::$fillable` includes `image`; JSON field `image_url` = `"{scheme}://{host[:port]}/images/menu/{image}"` or `null`.

- [ ] **Step 1: Write failing tests.** `MenuItemTest::test_image_url_is_built_from_the_request_host` (create item with `image => 'nasi-goreng.jpg'`, call `$this->getJson('http://localhost:8000/api/menu-items')`, assert `data.0.image_url` is `http://localhost:8000/images/menu/nasi-goreng.jpg`); `test_image_url_is_null_when_item_has_no_photo`; `test_image_url_follows_a_different_host` (same item requested via `http://192.168.1.5:8000/...` → `http://192.168.1.5:8000/images/menu/...`). Update the existing structure assertion to include `image_url`; keep `assertJsonMissingPath('data.0.image')` (the raw column must not leak). `SchemaTest::test_menu_items_has_a_nullable_image_column`. New `CorsTest::test_images_path_carries_cors_headers`: `$this->get('/images/menu/x.jpg', ['Origin' => 'http://localhost:5173'])` → response header `Access-Control-Allow-Origin` equals `*` (a 404 body is fine; the header is what matters).
- [ ] **Step 2: Run** `cd backend && C:/xampp/php/php.exe artisan test --filter="MenuItemTest|SchemaTest|CorsTest"` → FAIL.
- [ ] **Step 3: Implement.** Migration adds `$table->string('image')->nullable()->after('stock')`, `down()` drops it. Add `'image'` to `$fillable`. In `MenuItemResource::toArray` add `'image_url' => $this->image ? $request->getSchemeAndHttpHost().'/images/menu/'.$this->image : null` — host comes from the request, never `asset()`/`APP_URL` (§5.4). Add `'images/*'` to `cors.php` `paths`.
- [ ] **Step 4: Run** the full backend suite `C:/xampp/php/php.exe artisan test` → all PASS.
- [ ] **Step 5: Commit** `feat(backend): serve menu photos as image_url and allow CORS on /images`.

---

### Task 2: Source and commit the photos

**Files:**
- Create: `backend/public/images/menu/<slug>.jpg` (slug = lowercase hyphenated item name, e.g. `nasi-ayam-geprek.jpg`), `backend/database/seeders/FOTO-SUMBER.md`
- Scratch (not committed): `.scratch/photos/` for candidates

**Interfaces:**
- Produces: the final **name → filename** map (items without an acceptable photo have none), consumed verbatim by Task 3's migration and seeder. Put the map in the commit message body so Task 3 can copy it.

- [ ] **Step 1: Gather candidates** for all 22 items from Wikimedia Commons only, CC or public domain only (§5.1). Query `https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrnamespace=6&gsrsearch=<term>&prop=imageinfo&iiprop=url|extmetadata&format=json`. Use Indonesian/English dish names. Yakult's replacement is "Minuman Yogurt": a plain yogurt-drink bottle or glass; Air Mineral: unbranded bottle/glass; Susu Kotak: plain carton.
- [ ] **Step 2: Look at every candidate image with the Read tool before accepting it.** Reject wrong subject (the spec found "Risoles" → two people, "Nasi Goreng" → pattaya omelette-wrapped), reject any visible brand/logo (Aqua, Ultra Milk, Indomilk, Yakult), reject people-dominated shots. No acceptable photo → that item gets none (§5.2). Never trust the top search hit.
- [ ] **Step 3: Download at 400 px wide** via `https://commons.wikimedia.org/wiki/Special:FilePath/<File title>?width=400` into `backend/public/images/menu/`. Each file ≤ 120 KB.
- [ ] **Step 4: Write `FOTO-SUMBER.md`**: one row per photo with columns item name, filename, Commons file title, author, license, file-page URL.
- [ ] **Step 5: Verify** `ls backend/public/images/menu | wc -l` equals the row count in `FOTO-SUMBER.md`; `du -sh` of the folder is under ~2.5 MB; `grep -ri "yakult\|aqua\|ultra\|indomilk" backend/database/seeders/FOTO-SUMBER.md` prints nothing.
- [ ] **Step 6: Commit** `feat(backend): add menu photos with Commons attribution` (map in the body).

---

### Task 3: Seeder names the photos; one data migration for `ecomm`

**Files:**
- Modify: `backend/database/seeders/MenuItemSeeder.php`
- Create: `backend/database/migrations/2026_11_18_100001_fill_menu_item_images_and_rename_yakult.php`
- Test: `backend/tests/Feature/SeederTest.php`, `backend/tests/Feature/MenuImageMigrationTest.php` (new)

**Interfaces:**
- Consumes: the Task 2 map; `menu_items.image` from Task 1.
- Produces: seeder rows carry `image`; `Yakult` is seeded as `Minuman Yogurt`; the migration is an anonymous `Migration` whose `up()` fills `image` by name (its own embedded map — a migration must not depend on the seeder) and only then renames `Yakult` → `Minuman Yogurt`; `down()` renames back and sets every `menu_items.image` to null.

- [ ] **Step 1: Write failing seeder tests** in `SeederTest`: `test_no_trademark_names_are_seeded` (no row named `Yakult`; one named `Minuman Yogurt` with price 4000, stock 30, category `drink`); `test_every_seeded_image_file_exists_and_is_small` (each non-null `image`: `public_path('images/menu/'.$image)` exists and ≤ 150 KB); `test_every_photo_is_attributed` (each non-null image's filename and item name appear in `FOTO-SUMBER.md`); `test_no_orphan_photo_files` (every file in the folder is referenced by a seeded row).
- [ ] **Step 2: Write failing migration tests** in `MenuImageMigrationTest` (load with `$m = require database_path('migrations/<file>'); $m->up();`): `test_fills_images_and_renames_yakult` (insert a `Yakult` row with null image, run `up()`, assert name `Minuman Yogurt` **and** image non-null — the ordering trap in §5.5); `test_touches_no_transaction_rows` (create a paid transaction + item for the Yakult row; after `up()`, `transactions` and `transaction_items` contents are identical, compared via `DB::table(..)->get()->toArray()` before/after); `test_is_safe_on_an_empty_database` (no rows: `up()` and `down()` do not throw, counts stay 0); `test_down_restores_the_old_name_and_clears_images`; `test_migration_map_matches_the_seeder` (seed, snapshot `name => image`, null all images and rename `Minuman Yogurt` back to `Yakult`, run `up()`, assert the `name => image` map equals the snapshot — the drift guard between the two mappings).
- [ ] **Step 3: Run** both test files → FAIL.
- [ ] **Step 4: Implement.** Seeder tuple grows to `[name, category, price, stock, image|null]` and passes `image` to `create()`. Migration `up()`: for every map entry `DB::table('menu_items')->where('name', $n)->update(['image' => $f])` (the Yakult entry keyed `Yakult`), and only then `where('name','Yakult')->update(['name'=>'Minuman Yogurt'])`. `down()` as in Interfaces.
- [ ] **Step 5: Run** the full backend suite → PASS.
- [ ] **Step 6: Commit** `feat(backend): seed menu photos and migrate existing data without reseeding`.

---

### Task 4: `MenuItem.imageUrl` and the `MenuImage` widget

**Files:**
- Modify: `mobile/lib/models/menu_item.dart`
- Create: `mobile/lib/views/widgets/menu_image.dart`
- Test: `mobile/test/models_test.dart`, `mobile/test/menu_image_test.dart` (new)

**Interfaces:**
- Produces: `MenuItem({..., String? imageUrl})` (optional, so existing fixtures compile), `fromJson` reads `image_url` (null stays null). `class MenuImage extends StatelessWidget { const MenuImage({super.key, required String? url, required bool soldOut}); }` fills its parent, `BoxFit.cover`. A `ValueKey('menu-image-placeholder')` is on the no-photo / failed-load placeholder.

- [ ] **Step 1: Failing tests.** `models_test`: `fromJson` with `'image_url': 'http://h/images/menu/a.jpg'` → `imageUrl` equal; with `null` → `imageUrl` null. `menu_image_test`: (a) `url: null` → placeholder key found, no `Image`; (b) non-null url → an `Image` whose provider is a `NetworkImage` with that url; (c) inside a 175×131 `SizedBox`, an `Image.network` that errors (flutter_test's HTTP client answers 400) → after `pumpAndSettle` the placeholder key is found and `tester.getSize(find.byType(MenuImage))` is still 175×131 (Review Focus 1); (d) `soldOut: true` renders dimmed (a `ColorFiltered` or `Opacity` ancestor) and still renders with a null url.
- [ ] **Step 2: Run** `cd mobile && flutter test test/models_test.dart test/menu_image_test.dart` → FAIL.
- [ ] **Step 3: Implement.** `Image.network` with `fit: BoxFit.cover`, a `frameBuilder` showing a neutral surface box until the first frame, and an `errorBuilder` returning the placeholder. The placeholder is a tinted surface with a muted `Icons.restaurant_menu`, so it reads as "no photo", not as a broken image.
- [ ] **Step 4: Run** the two files → PASS; `flutter analyze` clean.
- [ ] **Step 5: Commit** `feat(mobile): read image_url and add MenuImage with a no-photo placeholder`.

---

### Task 5: Theme file and the new `MenuCard`

**Files:**
- Create: `mobile/lib/theme/app_theme.dart`
- Modify: `mobile/lib/main.dart` (use theme), `mobile/lib/views/widgets/menu_card.dart`
- Test: `mobile/test/app_theme_test.dart` (new), `mobile/test/menu_card_test.dart`

**Interfaces:**
- Produces: `abstract final class AppColors { static const Color accent, onAccent, sidebar, page, card, text, textSecondary, warning, danger; }` (the §7.3 values); `ThemeData buildAppTheme()` with `AppColors.accent` as primary, `AppColors.page` as scaffold background, card radius 14, control radius 10. This is the **only** place hex values live; every later task reads `AppColors`.
- `MenuCard` keeps `(item, quantityInCart, onTap)`; top-level `const int lowStockThreshold = 5` in `menu_card.dart`.

- [ ] **Step 1: Failing tests.** `app_theme_test`: `AppColors.accent == const Color(0xFFC6F24E)`, `sidebar == 0xFF0F1511`, `page == 0xFFEEF1EC`, `danger == 0xFFA4544F`, `warning == 0xFFB8701C`; `buildAppTheme().scaffoldBackgroundColor == AppColors.page`. `menu_card_test` (wrapper becomes 175×236): shows name, `Rp10.000`, `Sisa 15`; a `MenuImage` is present; `quantityInCart: 3` shows a `3` badge; sold out → `Habis`, tap fires nothing (keep existing); `stock: 5` → the `Sisa 5` text color is `AppColors.warning`, `stock: 6` → not; a long name (`'Nasi Ayam Geprek Spesial Level Lima Pakai Telur'`) at width 149 → `tester.takeException()` is null (Review Focus 2).
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** `app_theme.dart`; `main.dart` gets `theme: buildAppTheme()`. Rebuild `MenuCard`: white rounded card, 4:3 photo on top via `MenuImage`, name (2 lines, ellipsis), bold price, stock line; a count badge top-right of the photo in accent/onAccent; sold-out stays loudly marked (`Habis` in `AppColors.danger`, bold, photo dimmed) — anti-goal §4.1.
- [ ] **Step 4: Run** full `flutter test` → PASS; `flutter analyze` clean.
- [ ] **Step 5: Commit** `feat(mobile): add the palette theme and photo-led menu card`.

---

### Task 6: `AppShell`, the minimum-width guard, and `OrderPanel`

**Files:**
- Create: `mobile/lib/views/widgets/app_shell.dart`, `mobile/lib/views/widgets/order_panel.dart`
- Test: `mobile/test/app_shell_test.dart`, `mobile/test/order_panel_test.dart` (both new)

**Interfaces:**
- Produces: `enum AppSection { katalog, riwayat }`.
- `AppShell({super.key, required AppSection section, required ValueChanged<AppSection> onSection, required String cashierName, required VoidCallback onLogout, required Widget content, required Widget panel})` — 200 px dark sidebar (brand "Kasir Kantin", Katalog, Riwayat, cashier name, Keluar), expanding content, 320 px right panel. Keys `shell-sidebar` / `shell-panel` on the two fixed boxes. Below width 1024 it renders **only** a centered message ("Layar terlalu sempit. Perbesar jendela atau putar perangkat ke posisi landscape.") and builds neither `content` nor `panel`.
- `OrderPanel({super.key, required VoidCallback onPay})` reads `CatalogViewModel` through provider: title "Pesanan", one row per `CartLine` (name, `price × qty = subtotal`, − / + with the stock cap on +), empty text "Keranjang masih kosong.", total, and a lime **Bayar** button disabled when the cart is empty or `isSubmitting`, spinner while submitting. It calls `onPay` only; it never navigates.

- [ ] **Step 1: Failing tests.** `app_shell_test`: at 1280×800 the sidebar is 200 wide and the panel 320 (`tester.getSize` on the keys); tapping Riwayat calls `onSection(AppSection.riwayat)`; Keluar calls `onLogout`; the cashier name is shown; at 1023×800 the narrow message shows and marker widgets passed as `content`/`panel` are absent; resizing 1000 → 1280 in the same test brings the markers back, and a counter held in a parent `StatefulWidget` is unchanged (Review Focus 5). `order_panel_test`: empty cart → text shown and Bayar disabled; two lines → total equals `formatRupiah`; − on a qty-1 line removes it; + disabled at the stock cap; `isSubmitting` → Bayar disabled; **25 lines in a 320×700 panel** → `takeException` null and Bayar's rect lies inside the panel (Review Focus 3).
- [ ] **Step 2: Run** `flutter test test/app_shell_test.dart test/order_panel_test.dart` → FAIL.
- [ ] **Step 3: Implement** both widgets. Sidebar uses `AppColors.sidebar`, the active item is filled `AppColors.accent`; the line list is a scrolling `ListView` above a pinned total/Bayar footer.
- [ ] **Step 4: Run** the two files → PASS; analyze clean.
- [ ] **Step 5: Commit** `feat(mobile): add the three-column shell and the always-visible order panel`.

---

### Task 7: `HomeView` replaces `CatalogView`; delete the Cart screen

**Files:**
- Create: `mobile/lib/views/home_view.dart`, `mobile/lib/views/widgets/catalog_pane.dart`
- Delete: `mobile/lib/views/catalog_view.dart`, `mobile/lib/views/cart_view.dart`, `mobile/lib/views/widgets/cart_bar.dart`
- Modify: `mobile/lib/main.dart` (`home` → `HomeView`), `mobile/lib/views/payment_view.dart` (comments only, see Step 3)
- Test: `git mv mobile/test/catalog_view_test.dart mobile/test/home_view_test.dart` and update; update `mobile/test/payment_view_test.dart`

**Interfaces:**
- Consumes: `AppShell`, `OrderPanel`, `MenuCard`, `CatalogViewModel`, `AuthViewModel.cashierName`.
- Produces: `HomeView` (stateful; holds `AppSection _section`; `initState` keeps the post-frame `loadMenuItems()` call and its explanatory comment). `CatalogPane` = title "Katalog", `SegmentedButton` Makanan/Minuman, a refresh `IconButton` (tooltip `Muat ulang`, disabled while loading, SnackBar on a failed refresh when items are on screen — the old `_refresh` logic), and the grid with `SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 190, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio` tuned so nothing overflows). The loading spinner and error + "Coba lagi" states move over unchanged.
- `HomeView._pay` = the old `_PayBar._pay`: `catalog.checkout()`; null → SnackBar of `errorMessage` when non-null; else `navigator.push(MaterialPageRoute(builder: (_) => PaymentView(transaction: t)))`.
- Riwayat in this task still pushes the existing `HistoryView`; Task 8 replaces it.

- [ ] **Step 1: Port the tests first (they fail on the missing `HomeView`).** In `home_view_test`: the same cases as before, with `HomeView` and a 1280×800 surface (`tester.view.physicalSize` + `addTearDown(tester.view.reset)`); add `four columns at 1280` (8 fixture items: the first four cards share one row top via `tester.getTopLeft(...).dy`, the fifth is lower). In `payment_view_test`, every "open CartView, tap Bayar" path becomes "tap a `MenuCard`, tap the panel's Bayar"; assertions about returning now expect `HomeView` with the order panel still listing the lines after Ubah pesanan, and empty after a finished sale.
- [ ] **Step 2: Run** `flutter test` → FAIL.
- [ ] **Step 3: Implement**; delete the three old files; fix imports. In `payment_view.dart` the comments claiming a cart sits between the screens become false: `_endSale`'s `popUntil(isFirst)` stays (still correct) but update its comment, and change "Back to the cart" in `_changeOrder` to "Back to the order screen".
- [ ] **Step 4: Run** full `flutter test` → PASS; `flutter analyze` clean; `grep -rn "cart_view\|CartBar\|CatalogView" mobile/lib mobile/test` prints nothing.
- [ ] **Step 5: Commit** `feat(mobile): one working screen - catalogue and order side by side`.

---

### Task 8: Riwayat inside the shell with the detail panel

**Files:**
- Create: `mobile/lib/views/widgets/history_pane.dart`, `mobile/lib/views/widgets/transaction_detail_panel.dart`
- Delete: `mobile/lib/views/history_view.dart`, `mobile/lib/views/widgets/transaction_detail_sheet.dart`
- Modify: `mobile/lib/viewmodels/history_view_model.dart`, `mobile/lib/views/home_view.dart`
- Test: `mobile/test/history_view_model_test.dart`, `mobile/test/history_pane_test.dart` (new), `mobile/test/home_view_test.dart`

**Interfaces:**
- Produces on `HistoryViewModel`: `Transaction? get selected`, `void select(Transaction t)`; `selected` is cleared whenever the date changes.
- `HistoryPane`: date arrows + label top-right, two summary boxes (Total Pemasukan, Jumlah Transaksi), the transaction list; tapping a row calls `select`. `TransactionDetailPanel({required Transaction? transaction})` shows the old sheet's rows in the 320 px panel, or "Pilih transaksi untuk melihat rinciannya." when null.
- `HomeView` picks `content`/`panel` by `_section`: katalog → (`CatalogPane`, `OrderPanel`); riwayat → (`HistoryPane`, `TransactionDetailPanel`). Pane and panel must read one shared `HistoryViewModel` instance; where it is provided is the implementer's choice.

- [ ] **Step 1: Failing tests.** VM: `select` sets `selected`; `previousDay()` clears it. Pane: loading shows a spinner; error shows message + "Coba lagi" with the arrows still enabled (port the existing assertions); tapping a row shows that transaction's item names in the panel **while the list is still visible** and `find.byType(BottomSheet)` is empty; tapping a second row replaces the panel content. `home_view_test`: tapping sidebar Riwayat shows the date label and the panel placeholder; tapping Katalog returns with the cart lines intact.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement**; remove the temporary push of `HistoryView`.
- [ ] **Step 4: Run** full `flutter test` → PASS; analyze clean.
- [ ] **Step 5: Commit** `feat(mobile): history in the shell with the detail in the right panel`.

---

### Task 9: Login card and payment-page layout (visual only)

**Files:**
- Modify: `mobile/lib/views/login_view.dart`, `mobile/lib/views/payment_view.dart`
- Test: `mobile/test/payment_view_test.dart`, `mobile/test/login_view_test.dart` (new, small)

**Interfaces:**
- Payment layout (§6.1, §6.4): at ≥ 1024 wide a `Row` — QR large on the left; on the right the order total and summary, **Selesai** (large, `AppColors.accent` / `onAccent`), then **Ubah pesanan** and **Batal** side by side beneath it. Keep `PopScope(canPop: false)`, the `_Pressed` spinner logic, and every handler untouched. Keep the body scrollable so a 640 px-tall window cannot hide a button.
- Login: one centered white card on `AppColors.page`, brand text, same fields and messages.

- [ ] **Step 1: Failing tests.** Payment at 1280×800: the QR's center `dx` is less than Selesai's (QR left, actions right); all three buttons are hit-testable; at 1024×640 `takeException` is null and all three remain reachable (scroll with `ensureVisible` if needed). Every pre-existing payment behavior test still passes unchanged. Login: renders brand, two fields and "Masuk"; an `errorMessage` renders in `AppColors.danger`.
- [ ] **Step 2: Run** → FAIL on the new layout cases.
- [ ] **Step 3: Implement.** Move no logic.
- [ ] **Step 4: Run** full `flutter test` → PASS; analyze clean.
- [ ] **Step 5: Commit** `feat(mobile): landscape payment page and restyled login`.

---

### Task 10: Countdown in `PaymentViewModel`

**Files:**
- Modify: `mobile/lib/viewmodels/payment_view_model.dart`
- Test: `mobile/test/payment_view_model_test.dart`

**Interfaces:**
- Produces on `PaymentViewModel`:
  - `static const int countdownSeconds = 60;`
  - `int get secondsLeft` (starts 60), `bool get isExpired` (true once it hits 0), `bool get isRunning`.
  - `void startCountdown({required VoidCallback onExpired})` — `Timer.periodic(1 s)`, decrements, `notifyListeners()` each tick; at 0 cancels the timer, sets `isExpired`, then calls `onExpired` once. A second call while running is ignored.
  - `void stopCountdown()` — cancels the timer; the clock never restarts.
  - `_submit` calls `stopCountdown()` **before** awaiting the request (so Selesai, Batal and Ubah pesanan all kill the clock — §6.5), and `dispose()` calls `stopCountdown()` before `super.dispose()`.
  - The `_isSubmitting` guard is unchanged. The in-flight-at-zero window is the **known, documented hole** (§3.7, §6.5): add no handling and no test for it.

- [ ] **Step 1: Failing tests** (`testWidgets` + `tester.pump(const Duration(seconds: n))`; no new dependency): `secondsLeft` is 60 at start and 59 after 1 s; `onExpired` fires exactly once at 60 s, `isExpired` true, `isRunning` false; `complete()` at 10 s stops the clock (pump 120 s, `onExpired` never fires); same for `cancel()`; a `complete()` returning false (409) still leaves the clock dead (§6.5, second trap); `dispose()` before expiry → pump 120 s, `onExpired` never fires and the test ends with no pending timers (testWidgets fails on a leaked timer — this is the §10 proof); `startCountdown` twice does not double-tick.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** per Interfaces.
- [ ] **Step 4: Run** full `flutter test` → PASS; analyze clean.
- [ ] **Step 5: Commit** `feat(mobile): add the 60-second payment countdown to the view model`.

---

### Task 11: Countdown in `PaymentView` — display, expiry, retry

**Files:**
- Modify: `mobile/lib/views/payment_view.dart`
- Test: `mobile/test/payment_view_test.dart`

**Interfaces:**
- Consumes: `startCountdown`, `secondsLeft`, `isExpired` (Task 10).
- Display: large `MM:SS` text (`01:00`, `00:59`, …), a label ("Waktu pembayaran"), and a `LinearProgressIndicator` below with `value = secondsLeft / 60`. Keys `countdown-text` and `countdown-bar`. At `secondsLeft < 15` both use `AppColors.warning`; otherwise the accent family (a darker readable shade for the text).
- The clock starts from the provider's `create` (`..startCountdown(onExpired: ...)`), so it begins when the screen appears.
- Expiry runs the Ubah-pesanan flow with the message "Waktu pembayaran habis. Pesanan masih tersimpan." — extract the shared tail of `_changeOrder` into one private method rather than copy it. Cancel success → `navigator.pop()`, that SnackBar, `catalog.loadMenuItems()`, stale-stock SnackBar on reload failure. 401 → `_endSession`. 409 → `_endSale` (as Batal does). Any other failure → **stay**, show `00:00` and a **Coba lagi** button that calls `cancel()` again, disable Selesai, keep Ubah pesanan and Batal enabled; a successful retry follows the success path.

- [ ] **Step 1: Failing widget tests** (§11.6 requires widget-level proof; reuse the file's `MockClient` helpers and a 1280×800 surface):
  1. `01:00` initially, `00:59` after a 1 s pump.
  2. At 16 s left the text color is not `AppColors.warning`; at 14 s left it is.
  3. **Expiry cancels and keeps the cart:** pump 60 s with `/cancel` answering `_cancelledJson` → exactly one `POST /cancel`, `HomeView` showing, the order panel still lists the cart lines, the SnackBar text is visible, the menu was reloaded.
  4. **Bayar again claims a new transaction:** after test 3 tap Bayar; the mock returns id 9; `PaymentView` shows; two `POST /transactions` in total.
  5. **Cancel at expiry fails:** `/cancel` throws `http.ClientException` → still on the payment page, `00:00`, `Coba lagi` present, Selesai's `onPressed` is null, no navigation; make the mock succeed, tap `Coba lagi` → back on `HomeView` with the SnackBar.
  6. **Review Focus 4:** expiry `/cancel` answers 401 → the login screen shows and there is no `Coba lagi`.
  7. **Selesai kills the clock (§6.5, trap 1):** `/complete` delayed past 60 s while pending, then `paid` → zero `/cancel` calls and the outcome is "Transaksi selesai.".
  8. **A dialog does not expire (§6.5, trap 2):** `/complete` answers 409 → dialog shows; pump 120 s with it open → zero `/cancel` calls and the dialog is still there; Batal still works afterwards.
  9. **Leaving stops the clock:** tap Ubah pesanan (cancel ok), pump 120 s → no further `/cancel` call and the test ends with no pending timers.
- [ ] **Step 2: Run** `flutter test test/payment_view_test.dart` → FAIL on the new cases.
- [ ] **Step 3: Implement** per Interfaces.
- [ ] **Step 4: Run** full `flutter test` → PASS; `flutter analyze` clean.
- [ ] **Step 5: Commit** `feat(mobile): expire an unpaid QRIS after 60 seconds without losing the order`.

---

### Task 12: Responsive sweep, docs, and final verification

**Files:**
- Create: `mobile/test/layout_sweep_test.dart`
- Modify: `docs/superpowers/specs/2026-11-14-kantin-pos-design.md` (§6.2, §6.4, §6.5, §7, each with a dated revision note per new spec §9), `README.md`, `docs/superpowers/specs/2026-11-18-kantin-pos-skin-foto-design.md` (Status → disetujui)

- [ ] **Step 1: Sweep test.** For widths `[1024, 1100, 1280, 1440, 1920]` × heights `[640, 800]`: pump `HomeView` (22-item fixture including a long name and a sold-out item, cart with 3 lines), switch to Riwayat with a fixture day, and pump `PaymentView`; after each, `expect(tester.takeException(), isNull)`. At 1023 wide: the narrow message and no exception. It should already PASS; if any size throws, fix the widget, not the test.
- [ ] **Step 2: Docs.** Edit the four parent-spec sections listed in new spec §9, each with a dated revision note. In `README.md` replace the Keranjang / `CartView` / bottom-sheet statements (find them with `grep -n "Keranjang\|CartView\|bottom sheet" README.md`), mention `FOTO-SUMBER.md`, and add the note "jalankan `php artisan migrate`, bukan `migrate:fresh`".
- [ ] **Step 3: Full verification** (paste actual output into the report): `cd mobile && flutter analyze` (clean) · `flutter test` (all green) · `flutter build web` (success) · `cd ../backend && C:/xampp/php/php.exe artisan test` (all green) · `grep -rn "dart:io" mobile/lib mobile/test` (empty) · `git diff main -- mobile/pubspec.yaml` (no dependency change) · `grep -rniE "yakult|aqua|ultra milk|indomilk" backend/database/seeders backend/public mobile/lib` (empty, apart from the migration's `Yakult` key).
- [ ] **Step 4: Real run in Chrome.** Back up `ecomm` first (`C:/xampp/mysql/bin/mysqldump.exe -u root ecomm > .scratch/ecomm-before-photos.sql`), run `C:/xampp/php/php.exe artisan migrate` in `backend/` (**never** `migrate:fresh` / `db:seed`), start `artisan serve` on 8000 and `flutter run -d chrome --web-port 5173`, log in as `kasir`, and confirm with screenshots: photos load with no CORS errors in the console, four columns at 1280, placeholder for any photo-less item, order panel updates, the QRIS page counts down. Confirm `Minuman Yogurt` appears and old Yakult sales in Riwayat now read "Minuman Yogurt" (accepted in §5.3).
- [ ] **Step 5: Commit** `docs: record the skin, tablet layout and photo changes` (any sweep-driven fixes go in separate commits).
