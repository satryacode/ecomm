### Task 5: Theme file and the new `MenuCard`

**Files:**
- Create: `mobile/lib/theme/app_theme.dart`
- Modify: `mobile/lib/main.dart` (use theme), `mobile/lib/views/widgets/menu_card.dart`
- Test: `mobile/test/app_theme_test.dart` (new), `mobile/test/menu_card_test.dart`

**Interfaces:**
- Produces: `abstract final class AppColors { static const Color accent, onAccent, sidebar, page, card, text, textSecondary, warning, danger; }` (the §7.3 values); `ThemeData buildAppTheme()` with `AppColors.accent` as primary, `AppColors.page` as scaffold background, card radius 14, control radius 10. This is the **only** place hex values live; every later task reads `AppColors`.
- `MenuCard` keeps `(item, quantityInCart, onTap)`; top-level `const int lowStockThreshold = 5` in `menu_card.dart`.

- [ ] **Step 1: Failing tests.** `app_theme_test`: `AppColors.accent == const Color(0xFFC6F24E)`, `sidebar == 0xFF0F1511`, `page == 0xFFEEF1EC`, `danger == 0xFFA4544F`, `warning == 0xFFB8701C`; `buildAppTheme().scaffoldBackgroundColor == AppColors.page`. `menu_card_test` (wrapper becomes 175×236): shows name, `Rp10.000`, `Sisa 15`; a `MenuImage` is present; `quantityInCart: 3` shows a `3` badge; sold out → `Habis`, tap fires nothing (keep existing); `stock: 5` → the `Sisa 5` text color is `AppColors.warning`, `stock: 6` → not; a long name (`'Nasi Ayam Geprek Spesial Level Lima Pakai Telur'`) at width 149 → `tester.takeException()` is null (Review Focus 2).
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** `app_theme.dart`; `main.dart` gets `theme: buildAppTheme()`. Rebuild `MenuCard`: white rounded card, 4:3 photo on top via `MenuImage`, name (2 lines, ellipsis), bold price, stock line; a count badge top-right of the photo in accent/onAccent; sold-out stays loudly marked (`Habis` in `AppColors.danger`, bold, photo dimmed) — anti-goal §4.1.
- [ ] **Step 4: Run** full `flutter test` → PASS; `flutter analyze` clean.
- [ ] **Step 5: Commit** `feat(mobile): add the palette theme and photo-led menu card`.

