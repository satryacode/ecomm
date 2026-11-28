# Task 10 report: 60-second countdown in `PaymentViewModel`

Status: DONE
Commit: `4d60708` `feat(mobile): add the 60-second payment countdown to the view model` (branch `feat/kantin-backend`, not pushed)

## Changes

`mobile/lib/viewmodels/payment_view_model.dart`
- `static const int countdownSeconds = 60`; getters `secondsLeft`, `isExpired` (`secondsLeft == 0`), `isRunning` (timer non-null).
- `startCountdown({required VoidCallback onExpired})`: one-second `Timer.periodic`. Each tick decrements, stops the timer at zero, notifies listeners, then at zero calls `onExpired`. Ignored while running and after the clock has been stopped.
- `stopCountdown()`: cancels the timer and marks the clock as stopped for good. It does not notify listeners.
- `_submit` calls `stopCountdown()` after the unchanged `_isSubmitting` guard and before the await.
- `dispose()` calls `stopCountdown()` before `super.dispose()`.
- Added `import 'dart:async';`.

`mobile/test/payment_view_model_test.dart`: 8 `testWidgets` cases and a `_neverCalled` HTTP handler.
- starts at 60, drops one per second, one notification per tick
- `onExpired` fires exactly once at 60 s; `isExpired` true and `isRunning` false, also as seen from inside the callback
- `complete()` at 10 s stops the clock
- `cancel()` at 10 s stops the clock
- the clock is already stopped while the request is unanswered (pins "before the await")
- a 409 from `complete()` leaves the clock dead, and a later `startCountdown` is ignored
- `dispose()` before expiry: no callback, no further ticks, no pending timer
- a second `startCountdown` neither double-ticks nor replaces the first callback

`payment_view.dart` was not touched. No handling or test for the in-flight-at-zero hole. No new dependencies.

## RED / GREEN

RED: `flutter test test/payment_view_model_test.dart` before the implementation failed to compile, for example `The method 'startCountdown' isn't defined for the type 'PaymentViewModel'`, and the same for `isRunning`, `secondsLeft`, `isExpired`.

First run after implementing: 16 passed, 1 failed. The fault was in the test (`expect` inside the timer callback while `pump` was in progress); changed to `expectSync`.

GREEN: `+17: All tests passed!`

Mutation checks (temporary edits, file restored afterwards and the diff checked):
- Removing `stopCountdown()` from `dispose()`: 2 failures, including `dispose before expiry leaves no timer behind`, and a "A Timer is still pending" assertion.
- Removing `stopCountdown()` from `_submit`: 4 failures (complete, cancel, stopped-before-answer, 409).

Full run before commit: `flutter test` `+192: All tests passed!` (184 baseline + 8). `flutter analyze`: `No issues found!`.

## Self-review

- Every item under the brief's Interfaces is implemented; every case listed in Step 1 has a test.
- "The clock never restarts" is enforced by a flag, so it also holds if `startCountdown` is called after `complete()`, `cancel()`, expiry or `stopCountdown()`.
- No `dart:io`, no `flutter/material` import, no new catches, no user-visible strings.

## Notes for Task 11

- Neither `startCountdown` nor `stopCountdown` notifies listeners (the brief asks for a notification per tick only). The first notification comes after one second; `secondsLeft` is already 60 before that. A direct call to `stopCountdown()` does not rebuild anything; through `_submit` the existing `notifyListeners()` follows it.
- `onExpired` is called from the timer, so the view must check `mounted` in it as it does after other awaits.
- After expiry the clock is dead, so the "Coba lagi" retry calls `cancel()` again and `isExpired` stays true.

## Concerns

None beyond the documented in-flight-at-zero hole (spec §3.7, §6.5).
