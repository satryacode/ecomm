# Task 8 report: Riwayat inside the shell with the detail panel

**Status:** DONE_WITH_CONCERNS
**Commit:** `ce3bab5` `feat(mobile): history in the shell with the detail in the right panel`, on `feat/kantin-backend`. Not pushed or merged.

## Changes

- `mobile/lib/viewmodels/history_view_model.dart`: `selected` and `select(Transaction)`. `previousDay` / `nextDay` clear the selection at once. `select` is ignored while a day is loading (see Decisions).
- `mobile/lib/views/widgets/history_pane.dart` (new): "Riwayat" title, date arrows and label at top right, two summary boxes, the list. Loading, error with "Coba lagi", empty day, the progress bar over stale figures and server order are carried over from `HistoryView`. The selected row is filled `AppColors.accent` with `AppColors.onAccent` text.
- `mobile/lib/views/widgets/transaction_detail_panel.dart` (new): the old sheet's rows. The title and total stay put and the item rows scroll. A very large total shrinks. Null shows "Pilih transaksi untuk melihat rinciannya."
- `mobile/lib/views/home_view.dart`: content and panel follow `_section`; the push of `HistoryView` is gone. `_HomeViewState` holds `HistoryViewModel? _history`, above `AppShell`. `_openSection` ignores section changes while `CatalogViewModel.isSubmitting`.
- Deleted `history_view.dart` and `transaction_detail_sheet.dart`.

## Behaviour kept

- Each visit to Riwayat creates a new view model and loads today, as each push did. Pressing Riwayat while already there does nothing. Leaving disposes the view model; the existing `_disposed` guard covers a request still in flight.
- 401: `HistoryView` had no special handling, it showed "Sesi Anda sudah berakhir..." with "Coba lagi" and did not end the session. Unchanged, and now pinned by a screen test.
- Order edits stay locked in `CatalogViewModel` while submitting (untouched).

## Decisions beyond the brief

1. While the next date loads, the previous date's list stays on screen. A tap there would put a sale of the old date under the new date label, so `select` returns early while `isLoading`.
2. The list sits in a clipping transparent `Material`. Without it the selected row's lime fill painted above the list once the row was scrolled out (found by a pixel test).

## TDD evidence

RED, tests written first, `flutter test test/history_view_model_test.dart test/history_pane_test.dart test/home_view_test.dart`:

```
test/history_view_model_test.dart:186:20: Error: The getter 'selected' isn't defined for the type 'HistoryViewModel'.
test/history_view_model_test.dart:190:13: Error: The method 'select' isn't defined for the type 'HistoryViewModel'.
test/home_view_test.dart:698:24: Error: Undefined name 'HistoryPane'.
test/home_view_test.dart:196:21: Error: Undefined name 'TransactionDetailPanel'.
00:00 +0 -3: Some tests failed.
```

These are compile failures, so the individual cases (including the in-flight Riwayat ones) were not seen failing on behaviour.

First run after implementing:

```
large figures fit the narrowest column
  A RenderFlex overflowed by 51 pixels on the right.   (transaction_detail_panel.dart, total row)
00:15 +54 -1: Some tests failed.
```

Selected-row fill, test added during self-review, before the fix:

```
the fill of the selected sale stays inside the list
  Expected: not <4291228238>   Actual: <4291228238>    (0xFFC6F24E painted above the list)
```

GREEN, final run before commit (`TEMP`/`TMP` = `D:\Projects\ecomm\.scratch\tmp`):

```
flutter test      00:45 +171: All tests passed!
flutter analyze   No issues found!
```

## Tests

146 -> 171.

- `history_view_model_test.dart`: +4 (select; clearing on each arrow; ignored while loading). One comment updated.
- `history_pane_test.dart` (new): 13. No old history view test existed, so the error/arrow assertions were written from `HistoryView`'s behaviour.
- `home_view_test.dart`: +9, -1. The removed "Riwayat opens the history and Back returns to the catalogue" is replaced by "Riwayat shows today inside the shell, and Katalog brings the order back", which keeps its three checks (history gone, card shown, section is Katalog) with the Katalog button in place of Back. Also: reload per visit, resize keeps date and selection, 401, leaving or disposing mid-load, Riwayat during Bayar (accepted and failed), SnackBar at 1024.

## Self-review

- Colours only from `AppColors`; only `material_ui` imports; no `dart:io`; no new dependency; strings Indonesian.
- No references to `HistoryView` or `TransactionDetailSheet` remain in `lib/` or `test/`.
- SnackBar over Riwayat: arrows, summary boxes and the panel are clear of it; it covers the foot of the list only until it times out, and the last row is reachable afterwards.
- New files are `dart format` clean. Not run in a real browser (Task 12).

## Concerns

1. On Riwayat there is no route to pop, so a system Back (Android, or leaving the page in a browser) no longer returns to Katalog. This follows from the content switch; the sidebar is the way back.
2. A 401 on Riwayat still does not end the session. "Coba lagi" cannot succeed; Keluar is the way out. Pre-existing, kept as instructed.
3. Riwayat looks enabled while Bayar is in flight but ignores the tap. Keluar is still live during that window (unchanged).
4. The catalogue grid now returns to the top after visiting Riwayat, because the grid is rebuilt. Category and order are kept.
5. For Task 12: `README.md` lines 160 and 164 still list `history_view.dart` and `transaction_detail_sheet.dart`. The planned grep (`Keranjang|CartView|bottom sheet`) may not find them.

## Files

- `D:\Projects\ecomm\mobile\lib\viewmodels\history_view_model.dart`
- `D:\Projects\ecomm\mobile\lib\views\home_view.dart`
- `D:\Projects\ecomm\mobile\lib\views\widgets\history_pane.dart`
- `D:\Projects\ecomm\mobile\lib\views\widgets\transaction_detail_panel.dart`
- `D:\Projects\ecomm\mobile\test\history_view_model_test.dart`
- `D:\Projects\ecomm\mobile\test\history_pane_test.dart`
- `D:\Projects\ecomm\mobile\test\home_view_test.dart`

---

# Fix round 1: Back on Riwayat left the app

**Status:** DONE
**Commit:** `274d607` `fix(mobile): Back on Riwayat returns to Katalog`. Not pushed or merged.

## Finding

Riwayat stopped being a route, so a root Back went to the system. The order and the login are only in memory. This closes concern 1 above.

## Changes

- `mobile/lib/views/home_view.dart`: `PopScope` around `AppShell`. `canPop` is true only on Katalog; a blocked Back calls `_openSection(AppSection.katalog)`.
- `mobile/test/home_view_test.dart`: new test using `tester.binding.handlePopRoute()`. Back on Riwayat shows Katalog with the two-item order intact and no app exit; a second Back, on Katalog, reaches `SystemNavigator.pop`.
- The existing `canPop()` assertion is unchanged: `Navigator.canPop()` still means that no route is stacked on the shell.

## Evidence

RED, before the fix: `flutter test test/home_view_test.dart --plain-name "Back on Riwayat"`

```
Expected: <0>      (app exits)
  Actual: <1>
00:02 +0 -1: Some tests failed.
```

GREEN, on the committed code (`TEMP`/`TMP` = `D:\Projects\ecomm\.scratch\tmp`):

```
flutter test test/home_view_test.dart test/history_pane_test.dart test/payment_view_test.dart
00:14 +55: All tests passed!

flutter analyze
No issues found!
```

The full suite was not rerun in this round.

## Concerns

- Verified by widget test only; Android Back and the browser Back button were not tried on a device or in Chrome.
