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

