# Final review fix wave

Status: all four findings fixed. Commit `73b8ff2a17baae15bd87c167b698de0a03115dc3` on `feat/kantin-backend`. Not pushed, not merged.

## Changes

1. Riwayat amounts. `mobile/lib/views/widgets/history_pane.dart`: the ListTile now sets `leadingAndTrailingTextStyle` (titleMedium, w600, tabular figures) and `textColor: AppColors.text`. The style sets no colour of its own choosing; ListTile overwrites its colour with `textColor`, or `selectedColor` on the accent row.
2. Comments. `mobile/lib/views/payment_view.dart`: the class doc now lists the exits as in the 14 November spec (payment page section). The comment in `_complete` no longer says Batal is the only other way out.
3. Keluar. `mobile/lib/views/home_view.dart`: new `_logout` returns early while `catalog.isSubmitting`.
4. Countdown. `mobile/lib/viewmodels/payment_view_model.dart`: `_secondsLeft = max(0, countdownSeconds - timer.tick)`. The one README sentence about counting ticks was rewritten. No spec sentence said so (searched `README.md` and `docs/superpowers/specs` for tick, callback, countdown, clock, hitung mundur).

## Covering tests

- `history_pane_test.dart`: "the amount of a sale is large and dark, on a normal row and on a selected one" (rendered size >= 16, w600, tabular figures, colour `text` / `onAccent`).
- `home_view_test.dart`: "Keluar does nothing while Bayar is in flight, and logs out once it is accepted" and "... once it fails" (POST held on a Completer).
- `payment_view_model_test.dart`: "a timer that was held back counts every second it missed" and "a stall past the deadline expires the QR at the next firing, once". Coalesced ticks are driven without a new dependency: a `ZoneSpecification(createPeriodicTimer:)` from `dart:async` substitutes a hand-fired timer whose `tick` can jump.

## Red (before the fixes)

Command, from `mobile/`, with TEMP and TMP = `D:\Projects\ecomm\.scratch\tmp`:

`C:/src/flutter/bin/flutter test test/history_pane_test.dart test/home_view_test.dart test/payment_view_model_test.dart --concurrency=1`

```
Expected: a value greater than or equal to <16>
  Actual: <11.0>
00:03 +9 -1: D:/Projects/ecomm/mobile/test/history_pane_test.dart: the amount of a sale is large and dark, on a normal row and on a selected one [E]
Expected: true
  Actual: <false>
00:18 +45 -2: D:/Projects/ecomm/mobile/test/home_view_test.dart: Keluar does nothing while Bayar is in flight, and logs out once it is accepted [E]
Expected: true
  Actual: <false>
00:19 +45 -3: D:/Projects/ecomm/mobile/test/home_view_test.dart: Keluar does nothing while Bayar is in flight, and logs out once it fails [E]
00:21 +62 -4: D:/Projects/ecomm/mobile/test/payment_view_model_test.dart: a timer that was held back counts every second it missed [E]
  Expected: <14>
    Actual: <58>
00:21 +62 -5: D:/Projects/ecomm/mobile/test/payment_view_model_test.dart: a stall past the deadline expires the QR at the next firing, once [E]
  Expected: <0>
    Actual: <58>
00:21 +62 -5: Some tests failed.
```

## Green (focused)

`C:/src/flutter/bin/flutter test test/history_pane_test.dart test/home_view_test.dart test/payment_view_model_test.dart test/payment_view_test.dart --concurrency=1`

```
00:37 +100: All tests passed!
```

## Full suite and analyze

`C:/src/flutter/bin/flutter test --concurrency=2` (exit 0; baseline 220, plus 5 new)

```
00:51 +225: All tests passed!
```

`C:/src/flutter/bin/flutter analyze`

```
Analyzing mobile...
No issues found! (ran in 6.4s)
```

## Concerns

- `home_view.dart`, the comment in `_pay` ("Nothing else leaves a pending sale") is stale in the same way as finding 2: the expiry and Coba lagi also pop back to the order. It was not in the findings, so it is unchanged.
- The new countdown tests prove the view model follows `Timer.tick`. That real timers advance `tick` across a stall was checked by reading the SDK (`_internal/vm/lib/timer_impl.dart`, `_internal/js_runtime/lib/async_patch.dart`), not run on a device or in a browser. The web implementation only corrects `tick` once the lag exceeds one period, so about a second of lag can remain there.
- Time a device spends fully asleep may not be counted by the native timer clock. Not verified; the README says "may not".
- While Bayar is in flight Keluar still looks enabled and ignores the press, the same as the sidebar sections.
- No visual check of Riwayat in the running app.
- `progress.md` and the other untracked files in the SDD folder were already there and are not in the commit. `task.md` was not touched.
