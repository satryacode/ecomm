# Task 7 report: HomeView replaces CatalogView; Cart screen deleted

**Status:** DONE_WITH_CONCERNS (the task is complete; see Concerns)
**Commit:** `dbe7761` `feat(mobile): one working screen - catalogue and order side by side` on `feat/kantin-backend`. Not pushed or merged.

## Changes

- `mobile/lib/views/home_view.dart` (new): `HomeView` holds `_section` and the Makanan/Minuman selection `_category` (above `AppShell`, per the ruling). `initState` keeps the post-frame `loadMenuItems()` and its comment. `_pay` is the old `_PayBar._pay`; `_refresh` is the old `_refresh`. Riwayat pushes `HistoryView`; the sidebar marks Riwayat while it is up and Katalog again on return.
- `mobile/lib/views/widgets/catalog_pane.dart` (new): `CatalogPane(category, onCategory, onRefresh)` with `enum MenuCategory`. Title, `SegmentedButton`, Muat ulang (disabled while loading), spinner, error with Coba lagi, grid (`maxCrossAxisExtent: 190`, spacing 12, `childAspectRatio: 0.68`). The grid is keyed by category so switching starts at the top.
- `mobile/lib/views/widgets/app_shell.dart`: the `Scaffold` moved from around the whole shell to the content column (the narrow message gets its own). Every SnackBar on this screen, including those `PaymentView` shows after returning, now stays between the sidebar and the panel.
- `mobile/lib/main.dart`: `home` is `HomeView`; one comment updated.
- `mobile/lib/views/payment_view.dart`: comments only.
- `mobile/lib/theme/app_theme.dart`: dead `tabBarTheme` removed.
- Deleted `catalog_view.dart`, `cart_view.dart`, `widgets/cart_bar.dart`.
- Tests: `catalog_view_test.dart` -> `home_view_test.dart`; `payment_view_test.dart` ported; one test added to `app_shell_test.dart`.

## Choices that differ in detail from the brief

- The refresh logic lives in `HomeView` and reaches the pane as `onRefresh`. In the pane, a window shrunk while a refresh was in flight would dispose it and drop the failure message.
- `childAspectRatio` is 0.68. The ruling allowed anything up to 0.70, but 0.70 does not hold 4:3: at 1151 the photo is 142.8 x 103.9 where 107.1 is needed.
- The brief's check `grep -rn "cart_view\|CartBar\|CatalogView"` cannot print nothing: `CatalogView` is a substring of `CatalogViewModel`. With `-w` (whole words) it prints nothing.

## TDD evidence

RED, tests written first:

- `flutter test test/home_view_test.dart test/payment_view_test.dart`: both failed to load, `Error when reading 'lib/views/home_view.dart'`, `Couldn't find constructor 'HomeView'` (`+0 -2`).
- `flutter test test/app_shell_test.dart` with the new SnackBar test: `Expected: <200>  Actual: <0.0>` (`+11 -1`).

GREEN: the three files together, `+43: All tests passed!`

Mutation checks (temporary, then restored):

- Ratio 0.70: the 4:3 test fails (`width 1151.0, photo 1 is Size(142.8, 103.9)`).
- The previous `app_shell.dart` (outer Scaffold): all 7 SnackBar tests in `home_view_test.dart` fail.

Final, on the committed code:

- `flutter test`: `+144: All tests passed!` (124 baseline + 19 in `home_view_test`, 1 in `app_shell_test`)
- `flutter analyze`: `No issues found!`
- `grep -rnw "cart_view\|CartBar\|CatalogView" lib test`: no output

## Tests ported

- Both old catalogue cases are kept, now on `HomeView` at 1280x800.
- All 10 payment cases are kept. The route to payment is now: tap the `MenuCard`, tap the panel's Bayar (the mock answers `POST /transactions`). "Cart screen is back" assertions became `HomeView` plus the panel's lines; finished sales also assert the empty panel.
- The payment tests use 1280x600: wide enough for three columns, and still as short as the old default surface, so the three payment buttons are exercised on a short window.

New cases: four columns at 1280; 4:3 photos and no overflow at nine widths from 1024 to 1920; category switch; card to panel; spinner; Coba lagi; Muat ulang (success, failure with and without items); Bayar success and refusal; SnackBar clear of total and Bayar (1024 and 1280, and after Selesai and Ubah pesanan); shrink and restore keeps category and cart; resize with a SnackBar up; Riwayat and back; cashier name and Keluar.

## Self-review

- Only `material_ui` imports, no `dart:io`, no new dependencies or colours, all strings Indonesian.
- `dart format` applied to the three new files.
- `CatalogPane` holds no state, so nothing in it is lost on resize except the grid's scroll position.
- Not run in a real browser; verification is by widget tests (Task 12 covers the real run).

## Concerns

1. **The order is not locked while Bayar is in flight (up to the request timeout).** Cards, Riwayat and Keluar stay tappable. A card tapped then is not in the sale already sent, and Selesai empties the whole cart. The old Cart screen hid the cards, though its +/- buttons were live during the same window. Spec 6.1 says the order is locked while pending; it does not cover the in-flight moment. A fix would be to ignore cart changes while `isSubmitting`. Not done: outside the brief.
2. **Riwayat tapped during that same window** gets the payment screen pushed over the history. Ubah pesanan then returns to Riwayat, not the order screen. Task 8, which replaces the push with a content switch, removes this.
3. **Wider cards have spare space under the text** (about 30 px at 1280), the cost of a fixed ratio that fits the narrowest card. A computed `mainAxisExtent` would be tight at every width. A system text scale above 1 would squeeze the photo (no overflow).
4. **For Task 8:** a SnackBar covers the foot of the content column for about 4 s, so the bottom of the grid or list cannot be tapped there meanwhile. State held inside content or panel widgets is still lost below 1024.

---

# Fix round 1: the order could change while Bayar was in flight

**Status:** DONE
**Commit:** `f59fdab` `fix(mobile): lock the order while Bayar is in flight`. Not pushed or merged.

## Finding

A card or stepper tapped while the sale was being sent changed the cart but not the sale, and Selesai then emptied the whole cart.

## Changes

- `mobile/lib/viewmodels/catalog_view_model.dart`: `addToCart`, `increase` and `decrease` return early while `_isSubmitting`. `clearCart` and the stock sync are unchanged.
- `mobile/test/home_view_test.dart`: two screen tests (request accepted, request failed). Each holds the POST on a `Completer`, taps a card already in the order, a card not yet in it, + and -, and asserts the cart still equals the posted items. After the request finishes (and after Ubah pesanan on success), card, +, - and a new card all work again.
- The resize test is renamed to "shrinking the window and back keeps category and order".
- Cards and steppers are not drawn as disabled (optional in the ruling). Riwayat and Keluar are unchanged.

This closes concern 1 above. Concern 2 stands.

## Evidence

RED, before the guard: `flutter test test/home_view_test.dart --plain-name "in flight"`

```
Expected: [{'menu_item_id': 1, 'quantity': 2}]
  Actual: [{'menu_item_id': 1, 'quantity': 3}]
00:03 +0 -2: Some tests failed.
```

(Both tests failed this way.)

Covering tests, on the committed code (`TEMP`/`TMP` = `D:\Projects\ecomm\.scratch\tmp`):

```
flutter test test/home_view_test.dart test/catalog_view_model_test.dart test/order_panel_test.dart test/payment_view_test.dart
00:15 +57: All tests passed!

flutter analyze
No issues found!

flutter test
00:39 +146: All tests passed!
```

## Concerns

- A tap during the request is ignored with no visual cue other than the spinner on Bayar.
