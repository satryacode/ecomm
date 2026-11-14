import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/transaction.dart';
import '../services/api_service.dart';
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
      catalog.finishSale();
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Transaksi selesai.')));
      return;
    }

    // The sale is still pending, so stay on this screen: Batal is the only
    // other way out, and it must remain available.
    // A null message means the press was refused as a double press, so there
    // is nothing to tell the cashier.
    final message = payment.errorMessage;
    if (message == null) return;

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
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (payment.isSubmitting) return;

    setState(() => _completing = false);
    final cancelled = await payment.cancel();
    if (!context.mounted) return;

    if (cancelled) {
      catalog.finishSale();
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Transaksi dibatalkan.')));
      return;
    }

    final message = payment.errorMessage;
    if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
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
