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

