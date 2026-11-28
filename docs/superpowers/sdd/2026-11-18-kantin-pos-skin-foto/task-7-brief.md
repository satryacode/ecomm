### Task 7: `HomeView` replaces `CatalogView`; delete the Cart screen

**Files:**
- Create: `mobile/lib/views/home_view.dart`, `mobile/lib/views/widgets/catalog_pane.dart`
- Delete: `mobile/lib/views/catalog_view.dart`, `mobile/lib/views/cart_view.dart`, `mobile/lib/views/widgets/cart_bar.dart`
- Modify: `mobile/lib/main.dart` (`home` → `HomeView`), `mobile/lib/views/payment_view.dart` (comments only, see Step 3)
- Test: `git mv mobile/test/catalog_view_test.dart mobile/test/home_view_test.dart` and update; update `mobile/test/payment_view_test.dart`

**Interfaces:**
- Consumes: `AppShell`, `OrderPanel`, `MenuCard`, `CatalogViewModel`, `AuthViewModel.cashierName`.
- Produces: `HomeView` (stateful; holds `AppSection _section`; `initState` keeps the post-frame `loadMenuItems()` call and its explanatory comment). `CatalogPane` = title "Katalog", `SegmentedButton` Makanan/Minuman, a refresh `IconButton` (tooltip `Muat ulang`, disabled while loading, SnackBar on a failed refresh when items are on screen — the old `_refresh` logic), and the grid with `SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 190, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio` tuned so nothing overflows). The loading spinner and error + "Coba lagi" states move over unchanged.
- `HomeView._pay` = the old `_PayBar._pay`: `catalog.checkout()`; null → SnackBar of `errorMessage` when non-null; else `navigator.push(MaterialPageRoute(builder: (_) => PaymentView(transaction: t)))`.
- Riwayat in this task still pushes the existing `HistoryView`; Task 8 replaces it.

- [ ] **Step 1: Port the tests first (they fail on the missing `HomeView`).** In `home_view_test`: the same cases as before, with `HomeView` and a 1280×800 surface (`tester.view.physicalSize` + `addTearDown(tester.view.reset)`); add `four columns at 1280` (8 fixture items: the first four cards share one row top via `tester.getTopLeft(...).dy`, the fifth is lower). In `payment_view_test`, every "open CartView, tap Bayar" path becomes "tap a `MenuCard`, tap the panel's Bayar"; assertions about returning now expect `HomeView` with the order panel still listing the lines after Ubah pesanan, and empty after a finished sale.
- [ ] **Step 2: Run** `flutter test` → FAIL.
- [ ] **Step 3: Implement**; delete the three old files; fix imports. In `payment_view.dart` the comments claiming a cart sits between the screens become false: `_endSale`'s `popUntil(isFirst)` stays (still correct) but update its comment, and change "Back to the cart" in `_changeOrder` to "Back to the order screen".
- [ ] **Step 4: Run** full `flutter test` → PASS; `flutter analyze` clean; `grep -rn "cart_view\|CartBar\|CatalogView" mobile/lib mobile/test` prints nothing.
- [ ] **Step 5: Commit** `feat(mobile): one working screen - catalogue and order side by side`.

