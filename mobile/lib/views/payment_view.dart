import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/transaction.dart';
import '../services/api_service.dart';
import '../viewmodels/auth_view_model.dart';
import '../viewmodels/catalog_view_model.dart';
import '../viewmodels/payment_view_model.dart';

/// Shows the QR for one pending sale. Selesai and Batal are the only ways out.
class PaymentView extends StatefulWidget {
  const PaymentView({super.key, required this.transaction});

  final Transaction transaction;

  @override
  State<PaymentView> createState() => _PaymentViewState();
}

class _PaymentViewState extends State<PaymentView> {
  // Which button was pressed, so only that one shows the spinner.
  bool _completing = false;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          PaymentViewModel(context.read<ApiService>(), widget.transaction),
      // canPop false: no back gesture may abandon a sale the server holds as pending.
      child: PopScope(
        canPop: false,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Pembayaran'),
            automaticallyImplyLeading: false,
          ),
          body: Consumer<PaymentViewModel>(
            builder: (context, payment, _) => _buildBody(context, payment),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PaymentViewModel payment) {
    final textTheme = Theme.of(context).textTheme;
    final busy = payment.isSubmitting;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatRupiah(payment.transaction.total),
            style: textTheme.displayLarge,
          ),
          const SizedBox(height: 8),
          Text('Minta siswa scan QR berikut', style: textTheme.titleMedium),
          const SizedBox(height: 16),
          Image.asset('assets/qr_dummy.png', width: 280),
          const SizedBox(height: 8),
          Text(
            'QR contoh — nominal tidak ikut di dalam QR.',
            style: textTheme.bodySmall?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 200,
                child: FilledButton(
                  onPressed: busy ? null : () => _complete(context),
                  child: busy && _completing
                      ? const _Spinner()
                      : const Text('Selesai'),
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 200,
                child: OutlinedButton(
                  onPressed: busy ? null : () => _cancel(context),
                  child: busy && !_completing
                      ? const _Spinner()
                      : const Text('Batal'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _complete(BuildContext context) async {
    final payment = context.read<PaymentViewModel>();
    final catalog = context.read<CatalogViewModel>();
    final auth = context.read<AuthViewModel>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    // Display-level guard, the same job the disabled buttons do. A press that
    // lands before the disable renders would otherwise move the spinner onto
    // the other button while the first request is still running. The view
    // model's own guard is what actually stops a second request reaching the
    // server; this only keeps the screen honest about which one is busy.
    if (payment.isSubmitting) return;

    setState(() => _completing = true);
    final paid = await payment.complete();
    if (!context.mounted) return;

    if (paid) {
      await _endSale(catalog, navigator, messenger, 'Transaksi selesai.');
      return;
    }

    // A null message means the press was refused as a double press, so there
    // is nothing to tell the cashier.
    final message = payment.errorMessage;
    if (message == null) return;

    // A dead token cannot be retried, and this screen has no back button, so
    // end the session instead of leaving the cashier with nothing that works.
    if (payment.errorStatusCode == 401) {
      _endSession(auth, navigator, messenger, message);
      return;
    }

    // Anything else leaves the sale pending, so stay on this screen: Batal is
    // the only other way out, and it must remain available.
    // Both of the server's 409s mean the stock on screen may be stale.
    if (payment.errorStatusCode == 409) catalog.loadMenuItems();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Transaksi belum selesai'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _cancel(BuildContext context) async {
    final payment = context.read<PaymentViewModel>();
    final catalog = context.read<CatalogViewModel>();
    final auth = context.read<AuthViewModel>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (payment.isSubmitting) return;

    setState(() => _completing = false);
    final cancelled = await payment.cancel();
    if (!context.mounted) return;

    if (cancelled) {
      await _endSale(catalog, navigator, messenger, 'Transaksi dibatalkan.');
      return;
    }

    final message = payment.errorMessage;
    if (message == null) return;

    if (payment.errorStatusCode == 401) {
      _endSession(auth, navigator, messenger, message);
      return;
    }

    // cancel() answers 409 for exactly one reason: the sale is no longer
    // pending, so the server has already paid it or already cancelled it.
    // (TransactionController::cancel has no other 409 - the status check and
    // the zero-rows branch of its guarded UPDATE both answer
    // notPendingResponse.) The sale is over, and Selesai would answer 409 for
    // the same reason, so staying here would leave the cashier on a screen
    // with no working button and no back arrow. Report what the server said
    // and end the sale instead.
    if (payment.errorStatusCode == 409) {
      await _endSale(catalog, navigator, messenger, message);
      return;
    }

    // Anything else - a server that never answered - may well have left the
    // sale pending, so stay here and let the cashier try again.
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// The sale is over, however it ended: empty the cart, reload the stock it
  /// used up, and go back to the catalogue with [message].
  ///
  /// The pop comes before the reload so a dead server cannot hold the cashier
  /// on this screen for the ten seconds the request takes to time out.
  Future<void> _endSale(
    CatalogViewModel catalog,
    NavigatorState navigator,
    ScaffoldMessengerState messenger,
    String message,
  ) async {
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(message)));

    await catalog.finishSale();

    // The reload can fail, and the catalogue only shows its own error message
    // when the grid is empty. Without this the cashier is returned to a
    // catalogue still showing PRE-SALE stock with nothing saying the numbers
    // can no longer be confirmed, and keeps selling against them. Same
    // SnackBar, same reason as catalog_view.dart's _refresh().
    final failure = catalog.errorMessage;
    if (failure != null) {
      // Replace the outcome message rather than queueing behind it: a SnackBar
      // shown while another is already visible waits for that one to time out,
      // about four seconds, by which time the cashier has looked away. But the
      // outcome still matters - the sale really did end - so this says both
      // facts in one line instead of losing one of them.
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('$message Stok di layar mungkin sudah usang: $failure'),
        ),
      );
    }
  }

  /// The token is dead, so nothing on this screen can succeed again. Pop the
  /// pushed routes FIRST: main.dart swaps its `home` the moment isLoggedIn
  /// flips, so without this pop the login screen would be swapped in
  /// underneath while the payment screen stayed on top of it.
  void _endSession(
    AuthViewModel auth,
    NavigatorState navigator,
    ScaffoldMessengerState messenger,
    String message,
  ) {
    navigator.popUntil((route) => route.isFirst);
    auth.endSession();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
