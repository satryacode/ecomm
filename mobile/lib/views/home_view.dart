import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../viewmodels/auth_view_model.dart';
import '../viewmodels/catalog_view_model.dart';
import 'history_view.dart';
import 'payment_view.dart';
import 'widgets/app_shell.dart';
import 'widgets/catalog_pane.dart';
import 'widgets/order_panel.dart';

/// The one screen the cashier works on: the catalogue and the order, side by
/// side.
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  AppSection _section = AppSection.katalog;

  // Held here, above the shell, so a window shrunk too narrow and then
  // restored comes back on the same category.
  MenuCategory _category = MenuCategory.makanan;

  @override
  void initState() {
    super.initState();

    // initState runs while Flutter is still building the widget tree, and
    // loadMenuItems() calls notifyListeners() straight away to show the
    // spinner. Calling it here directly makes provider mark its widget dirty
    // mid-build, which Flutter reports as "setState() or markNeedsBuild()
    // called during build". Waiting for the frame to finish is the fix: by
    // then the tree is mounted and a rebuild is allowed.
    //
    // HistoryView does not need this because it creates its own view model in
    // build() and calls load() in the provider's `create`, where nothing is
    // listening yet. This view model is created in main.dart, above
    // MaterialApp, so it already has listeners by the time this screen opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogViewModel>().loadMenuItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();

    return AppShell(
      section: _section,
      onSection: _openSection,
      // Null only between logging out and the login screen replacing this one.
      cashierName: auth.cashierName ?? '',
      onLogout: auth.logout,
      content: CatalogPane(
        category: _category,
        onCategory: (category) => setState(() => _category = category),
        onRefresh: _refresh,
      ),
      panel: OrderPanel(onPay: _pay),
    );
  }

  /// Riwayat is a screen of its own, pushed over this one. The sidebar marks
  /// Katalog again once the cashier is back.
  Future<void> _openSection(AppSection section) async {
    // Already there: the catalogue, or a history screen still sliding in.
    if (section == _section) return;

    setState(() => _section = section);
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const HistoryView()));
    if (mounted) setState(() => _section = AppSection.katalog);
  }

  /// A failed refresh with items on screen keeps the grid and says so in a
  /// SnackBar. With an empty list, CatalogPane shows the message instead.
  Future<void> _refresh() async {
    final catalog = context.read<CatalogViewModel>();
    await catalog.loadMenuItems();

    final hasItems = catalog.foods.isNotEmpty || catalog.drinks.isNotEmpty;
    if (mounted && catalog.errorMessage != null && hasItems) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(catalog.errorMessage!)));
    }
  }

  Future<void> _pay() async {
    final catalog = context.read<CatalogViewModel>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final transaction = await catalog.checkout();
    if (!mounted) return;

    if (transaction == null) {
      // No message means checkout was refused as a double press: nothing to show.
      final message = catalog.errorMessage;
      if (message != null) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }

    // push, not pushReplacement: this screen stays underneath so "Ubah
    // pesanan" on the payment screen can come back to it with the order still
    // in it. Nothing else leaves a pending sale - PopScope(canPop: false) over
    // there blocks the back gesture and the browser's Back button.
    navigator.push(
      MaterialPageRoute(builder: (_) => PaymentView(transaction: transaction)),
    );
  }
}
