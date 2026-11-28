### Task 6: `AppShell`, the minimum-width guard, and `OrderPanel`

**Files:**
- Create: `mobile/lib/views/widgets/app_shell.dart`, `mobile/lib/views/widgets/order_panel.dart`
- Test: `mobile/test/app_shell_test.dart`, `mobile/test/order_panel_test.dart` (both new)

**Interfaces:**
- Produces: `enum AppSection { katalog, riwayat }`.
- `AppShell({super.key, required AppSection section, required ValueChanged<AppSection> onSection, required String cashierName, required VoidCallback onLogout, required Widget content, required Widget panel})` — 200 px dark sidebar (brand "Kasir Kantin", Katalog, Riwayat, cashier name, Keluar), expanding content, 320 px right panel. Keys `shell-sidebar` / `shell-panel` on the two fixed boxes. Below width 1024 it renders **only** a centered message ("Layar terlalu sempit. Perbesar jendela atau putar perangkat ke posisi landscape.") and builds neither `content` nor `panel`.
- `OrderPanel({super.key, required VoidCallback onPay})` reads `CatalogViewModel` through provider: title "Pesanan", one row per `CartLine` (name, `price × qty = subtotal`, − / + with the stock cap on +), empty text "Keranjang masih kosong.", total, and a lime **Bayar** button disabled when the cart is empty or `isSubmitting`, spinner while submitting. It calls `onPay` only; it never navigates.

- [ ] **Step 1: Failing tests.** `app_shell_test`: at 1280×800 the sidebar is 200 wide and the panel 320 (`tester.getSize` on the keys); tapping Riwayat calls `onSection(AppSection.riwayat)`; Keluar calls `onLogout`; the cashier name is shown; at 1023×800 the narrow message shows and marker widgets passed as `content`/`panel` are absent; resizing 1000 → 1280 in the same test brings the markers back, and a counter held in a parent `StatefulWidget` is unchanged (Review Focus 5). `order_panel_test`: empty cart → text shown and Bayar disabled; two lines → total equals `formatRupiah`; − on a qty-1 line removes it; + disabled at the stock cap; `isSubmitting` → Bayar disabled; **25 lines in a 320×700 panel** → `takeException` null and Bayar's rect lies inside the panel (Review Focus 3).
- [ ] **Step 2: Run** `flutter test test/app_shell_test.dart test/order_panel_test.dart` → FAIL.
- [ ] **Step 3: Implement** both widgets. Sidebar uses `AppColors.sidebar`, the active item is filled `AppColors.accent`; the line list is a scrolling `ListView` above a pinned total/Bayar footer.
- [ ] **Step 4: Run** the two files → PASS; analyze clean.
- [ ] **Step 5: Commit** `feat(mobile): add the three-column shell and the always-visible order panel`.

