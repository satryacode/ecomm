import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/api_service.dart';
import '../viewmodels/auth_view_model.dart';
import '../viewmodels/catalog_view_model.dart';
import '../viewmodels/history_view_model.dart';
import 'payment_view.dart';
import 'widgets/app_shell.dart';
import 'widgets/catalog_pane.dart';
import 'widgets/history_pane.dart';
import 'widgets/order_panel.dart';
import 'widgets/transaction_detail_panel.dart';

/// The one screen the cashier works on. Katalog shows the menu and the order
/// side by side; Riwayat shows a day's sales and the chosen one.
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

  // Also held above the shell, so the date and the chosen sale survive the
  // same resize. Each visit to Riwayat gets a new one; Katalog has none.
  HistoryViewModel? _history;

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
    // The history view model needs no such care: it is created on a tap, and
    // nothing listens to it until the next build. This one is created in
    // main.dart, above MaterialApp, so it already has listeners by the time
    // this screen opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogViewModel>().loadMenuItems();
    });
  }

  @override
  void dispose() {
    _history?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final (content, panel) = switch (_section) {
      AppSection.katalog => (
        CatalogPane(
          category: _category,
          onCategory: (category) => setState(() => _category = category),
          onRefresh: _refresh,
        ),
        OrderPanel(onPay: _pay),
      ),
      // Never null here: _openSection sets the two together.
      AppSection.riwayat => _historyColumns(_history!),
    };

    // Riwayat is not a route, so Back has nothing to pop there. Left alone it
    // would leave the app, losing the order and the login, which are only in
    // memory. It goes to Katalog instead; from Katalog it is not intercepted.
    return PopScope(
      canPop: _section == AppSection.katalog,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _openSection(AppSection.katalog);
      },
      child: AppShell(
        section: _section,
        onSection: _openSection,
        // Null only between logging out and the login screen replacing this
        // one.
        cashierName: auth.cashierName ?? '',
        onLogout: _logout,
        content: content,
        panel: panel,
      ),
    );
  }

  /// The list and, beside it, the detail: both read the same [history].
  (Widget, Widget) _historyColumns(HistoryViewModel history) {
    return (
      ChangeNotifierProvider.value(value: history, child: const HistoryPane()),
      ListenableBuilder(
        listenable: history,
        builder: (_, _) =>
            TransactionDetailPanel(transaction: history.selected),
      ),
    );
  }

  void _openSection(AppSection section) {
    if (section == _section) return;

    // A sale on its way to the server ends by pushing the payment screen over
    // whatever is showing. Over Riwayat, Ubah pesanan would then bring the
    // cashier back there instead of to the order.
    if (context.read<CatalogViewModel>().isSubmitting) return;

    setState(() {
      _section = section;
      // Every visit starts afresh: on today, with what the server has now.
      _history?.dispose();
      _history = section == AppSection.riwayat
          ? (HistoryViewModel(context.read<ApiService>())..load())
          : null;
    });
  }

  void _logout() {
    // Logging out takes this screen away, and _pay would then open no payment
    // screen for a sale on its way to the server: it would stay pending.
    if (context.read<CatalogViewModel>().isSubmitting) return;

    context.read<AuthViewModel>().logout();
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
