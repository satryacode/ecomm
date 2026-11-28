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

