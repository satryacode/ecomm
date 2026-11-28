# Task 11 report: countdown, expiry and retry in `PaymentView`

Status: DONE_WITH_CONCERNS
Commit: `08b8531` `feat(mobile): expire an unpaid QRIS after 60 seconds without losing the order` (branch `feat/kantin-backend`, not pushed)

## Changes

`mobile/lib/views/payment_view.dart`
- The provider's `create` starts the clock (`..startCountdown(onExpired: () => _expire(payment))`). Countdown state stays in the view model, so the Row/Column swap at 1024 cannot restart it.
- New `_Countdown` widget at the top of `_buildActions`: "Waktu pembayaran", large `MM:SS` (`countdown-text`), `LinearProgressIndicator` below (`countdown-bar`, `value = secondsLeft / 60`). Under 15 s both use `AppColors.warning`; otherwise the bar is `AppColors.accent` on an `AppColors.sidebar` track and the digits are `AppColors.accentText`.
- `_changeOrder`'s tail is now `_cancelKeepingOrder(payment, {notice})`, shared with expiry. It returns true only for a failure that keeps the screen (not 401, not 409).
- `_expire`: clears old SnackBars, calls the shared tail with "Waktu pembayaran habis. Pesanan masih tersimpan.", and on a kept screen sets `_expiryFailed`, which shows Coba lagi. Coba lagi calls `_expire` again.
- Selesai is disabled while `payment.isExpired`.
- Coba lagi sits beside the digits, so its appearance moves none of the buttons. While the first expiry cancel is in flight a spinner sits in that slot; during a retry the spinner is inside Coba lagi.
- If the menu reload fails after an expiry, one SnackBar carries both the expiry notice and the stale-stock warning (same reasoning as `_endSale`). Ubah pesanan's messages are unchanged.
- No handling for the in-flight-at-zero hole. The `isSubmitting` guard in `_expire` is the same double-press guard the other buttons have (it covers Coba lagi).

`mobile/lib/theme/app_theme.dart` (not in the brief's file list)
- Added `AppColors.accentText = Color(0xFF4F6B0A)`. The brief asks for a darker readable accent shade for the text and colours must come from `AppColors`; none existed. It is not in the spec §7.3 table. Contrast on the page background is about 5.4:1 (computed by hand).

`mobile/test/payment_view_test.dart`
- `_api`'s answer may now be a `Future`. Added a `_Server` fake and 16 tests.

## Brief Step 1 cases to tests

1. `the countdown starts at 01:00 and drops with each second`
2. `the countdown turns to the warning colour under 15 seconds` (16, 15 and 14 s; text and bar)
3. `an expired sale is cancelled and the order is kept`
4. `Bayar after an expiry claims a new transaction`
5. `an expiry that cannot cancel stays and offers Coba lagi`
6. `a 401 at expiry ends the session, with no Coba lagi`
7. `Selesai stops the clock while its request is on its way`. The request is sent at 00:05 and answered after the 60 s mark, within `ApiService`'s 10 s timeout. It also asserts the clock stays at 00:05, because zero cancel calls alone would be satisfied by the view model's `_isSubmitting` guard.
8. `the clock does not expire a sale behind a dialog`
9. `leaving the payment screen stops the clock`

Extra: failed retry then dead clock; busy state during the expiry cancel; 409 at expiry; failed reload after expiry; resize does not restart the clock; countdown, Coba lagi and all buttons on screen at 1280x800 and 1024x640 with 25 lines, with Selesai not moving.

## RED / GREEN

RED (`flutter test test/payment_view_test.dart`, tests plus the `accentText` constant only): `+19 -14: Some tests failed.` All countdown cases failed except cases 8 and 9, which pass trivially when there is no clock; the mutations below show they bite.

First GREEN run: 32 passed, 1 failed. The fault was in the resize test (`pumpAndSettle` let a tick pass); it now uses `pump()`, which advances no time. Then `+33: All tests passed!`

Mutation checks (temporary edits, restored afterwards):

| Mutation | Failing tests |
|---|---|
| no `stopCountdown()` in `_submit` | cases 7 and 8 |
| no `stopCountdown()` in `_submit` or `dispose` | many, including case 9 (pending timer) |
| Selesai left enabled when expired | case 5, failed retry |
| no `clearSnackBars()` in `_expire` | case 5 |

Full run before commit: `flutter test` `+208: All tests passed!` (192 baseline + 16). `flutter analyze`: `No issues found!`. No `dart:io` or `package:flutter/material` under `lib` or `test`. No new dependencies.

## Self-review

- Every Interfaces item is implemented.
- `onExpired` checks `mounted`. Every button press stops the clock before its await, so it cannot fire behind the dialog or during a button-initiated pop.
- `_cancelKeepingOrder` now uses the State's `context` and `mounted` in place of the Consumer's; both resolve to the same navigator, messenger and providers.
- Layout measured in the widget tests at 1024x640 with Coba lagi showing: countdown digits start at y=110.7, Ubah pesanan/Batal end at y=593.3.

## Concerns

1. **A lost cancel response can empty the cart.** If the expiry `/cancel` succeeds on the server but the response is lost (timeout, dropped connection), Coba lagi gets 409 "Transaksi ini sudah dibatalkan." (`TransactionController::notPendingResponse`) and the brief's `409 → _endSale` empties the cart, against §6.3 "keranjang tetap utuh". Ubah pesanan already behaves this way after a lost response. Implemented as briefed. A fix needs a decision, for example the server answering 200 to cancelling an already failed sale, or the app telling the two 409 messages apart.
2. At 1024x640 the failure SnackBar covers the lower 21 px of Ubah pesanan and Batal (SnackBar top y=572) until it times out. Their centres stay tappable, and Coba lagi is unaffected. Failed Batal and Ubah pesanan already showed a SnackBar there.
3. `AppColors.accentText` is a new palette entry (see above); it needs a ruling like `soldOutCard`.
4. Not checked on a running app or device; appearance is verified by widget tests only.
5. Carried over from Task 10: the clock counts timer callbacks, not elapsed time, so a stalled or suspended app lets the QR outlive 60 s.
