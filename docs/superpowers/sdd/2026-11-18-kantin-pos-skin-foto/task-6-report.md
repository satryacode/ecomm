# Task 6 report: AppShell, minimum-width guard, OrderPanel

**Status:** DONE_WITH_CONCERNS (the task is complete; the concerns are for Task 7 and later)
**Commit:** `aab81f4` `feat(mobile): add the three-column shell and the always-visible order panel` on `feat/kantin-backend`. Not pushed or merged.

## Changes

`mobile/lib/views/widgets/app_shell.dart` (new)

- `enum AppSection { katalog, riwayat }` and `AppShell` with the signature from the brief.
- Row of a 200 px sidebar (key `shell-sidebar`), the expanding content, and a 320 px white panel (key `shell-panel`).
- Sidebar: `AppColors.sidebar`, brand "Kasir Kantin", Katalog, Riwayat, spacer, cashier name (one line, ellipsis), Keluar. The active item is filled `AppColors.accent` with `onAccent` text and icon. The colours are set on each button, because the theme draws text buttons in the dark text colour.
- Below `minimumShellWidth` (1024) only the centred message is built.
- `AppShell` contains a `Scaffold` and applies `SafeArea` per column, as there is no AppBar.

`mobile/lib/views/widgets/order_panel.dart` (new)

- `OrderPanel(onPay)`: title "Pesanan", scrolling `ListView` of lines, empty text, pinned total and full-width lime Bayar.
- Stock cap on +, the row text, `canPay` and the spinner are carried over from `cart_view.dart`. It calls `onPay` only.
- Each line is a custom row rather than a `ListTile`, to fit 320 px.

Nothing existing was modified. `CartView` and `CartBar` are untouched (Task 7). No new dependencies, no new colour constants.

## TDD evidence

RED: both test files were written first and run with
`flutter test test/app_shell_test.dart test/order_panel_test.dart`:

```
test/order_panel_test.dart:10:8: Error: Error when reading 'lib/views/widgets/order_panel.dart': The system cannot find the file specified
test/order_panel_test.dart:50:20: Error: Method not found: 'OrderPanel'.
00:00 +0 -2: Some tests failed.
```

(`app_shell_test.dart` failed to load the same way.)

GREEN: same command after implementing: `00:04 +22: All tests passed!`

One test was added after GREEN ("the - and + icons are not drawn in the accent"). It passed straight away, so it is a regression guard and was not seen failing.

Final, after the last edit (formatting, and `Colors.transparent` replaced by `null`):

- `flutter test`: `00:27 +124: All tests passed!` (101 baseline + 23 new: 11 shell, 12 panel)
- `flutter analyze`: `No issues found!`

## Files

- `mobile/lib/views/widgets/app_shell.dart`
- `mobile/lib/views/widgets/order_panel.dart`
- `mobile/test/app_shell_test.dart`
- `mobile/test/order_panel_test.dart`

## Self-review

- Every brief test case is covered, plus: exact 1024 boundary with a long cashier name, a 320 px window, active-fill switching, sidebar contrast above 4.5, long item name with a large total.
- "Builds neither" is checked with a build counter, not only by absent text.
- Control colours checked: sidebar buttons set explicitly; IconButton defaults to `onSurfaceVariant` (secondary text); Bayar is accent with `onAccent`; the spinner uses the theme's dark colour.
- Colours come only from `AppColors`; imports are `material_ui`; no `dart:io`; all strings Indonesian.
- `dart format` applied to the four new files only.
- The widgets were not run in a real browser; verification is by widget tests (Task 12 covers the real run).

## Concerns

1. **Task 7/8, state below the shell is lost on resize.** The brief requires that `content` and `panel` are not built below 1024, so any `State` inside them is discarded. The cart survives (view model), and so will `_section` in `HomeView`. A Makanan/Minuman selection held inside `CatalogPane`'s own state would reset, against Review Focus 5 ("same cart/selection is back"). Hold it in `HomeView` or a view model. The same applies to Task 8: a `HistoryViewModel` created inside the pane would be recreated and reload. Scroll positions reset too. This is noted in the `AppShell` doc comment.
2. **Task 7, SnackBars cover Bayar.** A default SnackBar spans the bottom of the shell's `Scaffold`, so a checkout or stale-stock message will overlap the panel's footer while shown. The old Cart screen kept the SnackBar above its pay bar.
3. **Minor, very short windows.** Only a minimum width is guarded. The sidebar and panel footer have fixed heights, so a window a few hundred pixels tall or less would overflow. The planned sweep heights (640, 800) are well above that; 640 is tested here for the shell with empty slots.
