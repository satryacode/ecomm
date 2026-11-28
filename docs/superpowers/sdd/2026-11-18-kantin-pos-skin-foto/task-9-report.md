# Task 9 report: login card and payment-page layout (visual only)

Status: DONE
Commit: `37ab72c` `feat(mobile): landscape payment page and restyled login` (branch `feat/kantin-backend`, not pushed)

## Changes

### Payment page (`mobile/lib/views/payment_view.dart`)
- Body width >= 1024 (`minimumShellWidth`, reused from `app_shell.dart`): a `Row`. Left: the instruction text, the QR on a white card (280 to 520 px, sized from the body's width and height, `BoxFit.contain` so the 290 px asset is drawn larger), the caption. Right (416 px): bold total, order lines, Selesai, then Ubah pesanan and Batal side by side.
- Below 1024: the same two blocks stacked, QR at 280. No too-narrow message here, because the buttons are the only way off this screen.
- Selesai: explicit `AppColors.accent` / `onAccent`, 64 px high, bold `titleLarge`. Disabled colours still fall back to the default (checked in `material_ui` 1.11.0 `ButtonStyleButton.defaultColor`).
- Ubah pesanan and Batal: 48 px high, equal width. Batal is drawn in `AppColors.danger` (spec 7.3, "Bahaya / batal").
- Order lines (`_OrderSummary`): from `transaction.items`, in a box capped at 176 px that scrolls on its own, so a long order does not push the buttons away.
- The whole body stays in a `SingleChildScrollView`.
- `Colors.grey` replaced with `AppColors.textSecondary`.
- Unchanged: `PopScope(canPop: false)`, `_Pressed`, spinner logic, `_complete`, `_cancel`, `_changeOrder`, `_endSale`, `_endSession`, the provider `create`.

### For Task 11
The right column is its own method, `_buildActions`, a stretched `Column`. The countdown and "Coba lagi" can be added as children. At 1024x640 the column is about 404 px in a 536 px usable height (computed, not asserted), so roughly 130 px is free. If Task 11 uses more than that, the page scrolls.

### Login (`mobile/lib/views/login_view.dart`)
- White card centred on `AppColors.page`, bold brand text, 48 px Masuk button; same fields and messages.
- Local `border: OutlineInputBorder()` deleted on both fields, so the themed radius holds with and without focus.
- Error in `AppColors.danger`, hint in `AppColors.textSecondary`.
- Added a `SingleChildScrollView`: the card did not scroll before and overflowed by 129 px on a 320 px-high window (seen in RED).

## TDD evidence

RED, `flutter test test/payment_view_test.dart test/login_view_test.dart` before the implementation: `+14 -8: Some tests failed.` Failures:
- login: white card on page colour; themed corners; error in danger; short window (`A RenderFlex overflowed by 129 pixels on the bottom.`)
- payment: QR left / actions right; large accent Selesai; long order at 1280x800; long order at 1024x640

Passing already in RED, kept as regression guards: login brand/fields; the 800x600 and 1024x360 reachability cases; the stacked layout below 1024. The 10 existing payment tests passed.

First GREEN run: `+20 -2`, both long-order cases with a `StateError` from the test itself (the scrollable finder was anchored on a row that is recycled while scrolling). Finder re-anchored on the `ListView`; then `+22: All tests passed!`. The `BoxFit.contain` assertion was added together with the implementation, so it has no RED run.

Final, run once before the commit: `flutter test` `+184: All tests passed!` (172 baseline + 12 new); `flutter analyze` `No issues found!`.

## Files
- `mobile/lib/views/payment_view.dart`
- `mobile/lib/views/login_view.dart`
- `mobile/test/payment_view_test.dart`: new layout tests; helpers gained optional `size` and `pendingJson` parameters with the old values as defaults. No existing test body changed.
- `mobile/test/login_view_test.dart` (new)

## Self-review
- Diff of the views shows layout and style only; no handler line changed.
- No hex values or `Colors.*` outside the theme file in the touched views.
- No new dependency (`dart:math` is the SDK).

## Concerns
1. Not checked by eye in a running app; verification is widget geometry and styles only.
2. The QR now sits in a square box. The dummy is square. A tall real QRIS poster swapped in under the same name would be letterboxed to fit: larger than before in the two-column layout at 1280x800, narrower than before in the stacked layout (280 px box).
3. On a long order the lines scroll inside their box with no permanent scroll indicator; the total above stays visible.
4. `dart format` would still reflow a few lines in both view files; the files had formatter drift before this task, so no whole-file format was run.
