### Task 8: Riwayat inside the shell with the detail panel

**Files:**
- Create: `mobile/lib/views/widgets/history_pane.dart`, `mobile/lib/views/widgets/transaction_detail_panel.dart`
- Delete: `mobile/lib/views/history_view.dart`, `mobile/lib/views/widgets/transaction_detail_sheet.dart`
- Modify: `mobile/lib/viewmodels/history_view_model.dart`, `mobile/lib/views/home_view.dart`
- Test: `mobile/test/history_view_model_test.dart`, `mobile/test/history_pane_test.dart` (new), `mobile/test/home_view_test.dart`

**Interfaces:**
- Produces on `HistoryViewModel`: `Transaction? get selected`, `void select(Transaction t)`; `selected` is cleared whenever the date changes.
- `HistoryPane`: date arrows + label top-right, two summary boxes (Total Pemasukan, Jumlah Transaksi), the transaction list; tapping a row calls `select`. `TransactionDetailPanel({required Transaction? transaction})` shows the old sheet's rows in the 320 px panel, or "Pilih transaksi untuk melihat rinciannya." when null.
- `HomeView` picks `content`/`panel` by `_section`: katalog → (`CatalogPane`, `OrderPanel`); riwayat → (`HistoryPane`, `TransactionDetailPanel`). Pane and panel must read one shared `HistoryViewModel` instance; where it is provided is the implementer's choice.

- [ ] **Step 1: Failing tests.** VM: `select` sets `selected`; `previousDay()` clears it. Pane: loading shows a spinner; error shows message + "Coba lagi" with the arrows still enabled (port the existing assertions); tapping a row shows that transaction's item names in the panel **while the list is still visible** and `find.byType(BottomSheet)` is empty; tapping a second row replaces the panel content. `home_view_test`: tapping sidebar Riwayat shows the date label and the panel placeholder; tapping Katalog returns with the cart lines intact.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement**; remove the temporary push of `HistoryView`.
- [ ] **Step 4: Run** full `flutter test` → PASS; analyze clean.
- [ ] **Step 5: Commit** `feat(mobile): history in the shell with the detail in the right panel`.

