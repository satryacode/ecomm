import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/transaction.dart';
import '../models/transaction_item.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../viewmodels/auth_view_model.dart';
import '../viewmodels/catalog_view_model.dart';
import '../viewmodels/payment_view_model.dart';
import 'widgets/app_shell.dart';

/// Shows the QR for one pending sale. There is no back button or back gesture.
/// The screen closes only when:
///
/// * Selesai, Ubah pesanan or Batal succeeds;
/// * the cancel sent when the time runs out, or by Coba lagi, succeeds;
/// * any request is answered 401, which ends the session;
/// * a cancel (Ubah pesanan, Batal, the expiry or Coba lagi) is answered 409,
///   because the sale is no longer pending.
class PaymentView extends StatefulWidget {
  const PaymentView({super.key, required this.transaction});

  final Transaction transaction;

  @override
  State<PaymentView> createState() => _PaymentViewState();
}

/// What started the request in flight, so only that button shows a spinner.
/// [waktuHabis] is the expiry and its Coba lagi.
enum _Pressed { selesai, ubahPesanan, batal, waktuHabis }

/// Below this many seconds the countdown turns to the warning colour.
const int _warningSeconds = 15;

const double _pagePadding = 24;
const double _columnGap = 32;

/// The width of the order and its buttons.
const double _actionsWidth = 416;

const double _qrPadding = 16;
const double _smallestQr = 280;
const double _largestQr = 520;

/// The height taken by the page padding and by what surrounds the QR.
const double _aroundQr = 180;

/// The QR's side in the two-column layout: as large as the left column holds
/// without making the page scroll, between [_smallestQr] and [_largestQr].
double _wideQrSize(BoxConstraints body) {
  final width =
      body.maxWidth -
      2 * _pagePadding -
      _columnGap -
      _actionsWidth -
      2 * _qrPadding;
  final height = body.maxHeight - _aroundQr;
  return min(width, height).clamp(_smallestQr, _largestQr);
}

class _PaymentViewState extends State<PaymentView> {
  _Pressed? _pressed;

  // The time ran out and the sale could not be cancelled: Coba lagi is the
  // way to try again.
  bool _expiryFailed = false;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // The clock starts with the view model, as the screen appears.
      create: (context) {
        final payment = PaymentViewModel(
          context.read<ApiService>(),
          widget.transaction,
        );
        return payment..startCountdown(onExpired: () => _expire(payment));
      },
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

  /// The QR on the left, facing the student; the order and its buttons on the
  /// right, for the cashier. Narrower than [minimumShellWidth] the two stack.
  /// There is no too-narrow message here: these buttons are the only way off
  /// the screen, so they are always built.
  Widget _buildBody(BuildContext context, PaymentViewModel payment) {
    return LayoutBuilder(
      builder: (context, body) {
        final actions = _buildActions(context, payment);

        return Center(
          // Scrollable so a short window cannot clip the buttons. Center gives
          // the scroll view loose constraints, so it stays centred when there
          // is room and only scrolls when there is not.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(_pagePadding),
            child: body.maxWidth >= minimumShellWidth
                ? Row(
                    children: [
                      Expanded(child: _QrCode(size: _wideQrSize(body))),
                      const SizedBox(width: _columnGap),
                      SizedBox(width: _actionsWidth, child: actions),
                    ],
                  )
                : Column(
                    children: [
                      const _QrCode(size: _smallestQr),
                      const SizedBox(height: _columnGap),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _actionsWidth,
                        ),
                        child: actions,
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  /// The time left, what is being paid, then the three buttons.
  Widget _buildActions(BuildContext context, PaymentViewModel payment) {
    final textTheme = Theme.of(context).textTheme;
    final busy = payment.isSubmitting;
    final sale = payment.transaction;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Coba lagi sits beside the clock, so its arrival does not move the
        // buttons below.
        _Countdown(
          secondsLeft: payment.secondsLeft,
          trailing: _buildExpiryControl(payment),
        ),
        const SizedBox(height: 12),
        // A very large total shrinks rather than breaking in two.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatRupiah(sale.total),
            style: textTheme.displayLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _OrderSummary(items: sale.items),
        const SizedBox(height: 24),
        // Selesai is the only filled button and sits on its own row above the
        // other two. Three identical-looking buttons side by side on the
        // screen where money changes hands is how a cashier taps "Selesai"
        // when they meant "Batal".
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.onAccent,
            minimumSize: const Size.fromHeight(64),
            textStyle: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          // An expired QR can no longer be paid.
          onPressed: busy || payment.isExpired
              ? null
              : () => _complete(context),
          child: busy && _pressed == _Pressed.selesai
              ? const _Spinner()
              : const Text('Selesai'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: busy ? null : () => _changeOrder(context),
                child: busy && _pressed == _Pressed.ubahPesanan
                    ? const _Spinner()
                    : const Text('Ubah pesanan'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: busy ? null : () => _cancel(context),
                child: busy && _pressed == _Pressed.batal
                    ? const _Spinner()
                    : const Text('Batal'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// What stands beside the clock once the time is up: a spinner while the
  /// first cancel is on its way, and Coba lagi after one has failed.
  Widget? _buildExpiryControl(PaymentViewModel payment) {
    final expiring = payment.isSubmitting && _pressed == _Pressed.waktuHabis;

    if (!_expiryFailed) return expiring ? const _Spinner() : null;

    return OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size(128, 48)),
      onPressed: payment.isSubmitting ? null : () => _expire(payment),
      child: expiring ? const _Spinner() : const Text('Coba lagi'),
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

    setState(() => _pressed = _Pressed.selesai);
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

    // Anything else keeps the cashier here. Ubah pesanan and Batal must remain
    // available: they are the ways on from a sale that is still pending, and if
    // it turns out not to be, the 409 they get closes it.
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

    setState(() => _pressed = _Pressed.batal);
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

  /// The student changed their mind, or the cashier typed the wrong number.
  /// The sale on the server is cancelled like any other - the money trail
  /// keeps the failed row - but the cart is NOT emptied, because re-entering
  /// the whole order is exactly what this button exists to avoid.
  Future<void> _changeOrder(BuildContext context) async {
    final payment = context.read<PaymentViewModel>();

    if (payment.isSubmitting) return;

    setState(() => _pressed = _Pressed.ubahPesanan);
    await _cancelKeepingOrder(payment);
  }

  /// The time ran out, or the cashier pressed Coba lagi after that cancel
  /// failed. An unpaid sale is cancelled and the order is kept. When the
  /// cancel fails the sale may still be pending, so this screen stays and
  /// offers Coba lagi: the clock is dead and will not ask again.
  Future<void> _expire(PaymentViewModel payment) async {
    if (!mounted || payment.isSubmitting) return;

    // A message about an earlier attempt must not delay the outcome of this
    // one.
    ScaffoldMessenger.of(context).clearSnackBars();

    setState(() => _pressed = _Pressed.waktuHabis);
    final stayed = await _cancelKeepingOrder(
      payment,
      notice: 'Waktu pembayaran habis. Pesanan masih tersimpan.',
    );
    if (stayed && mounted) setState(() => _expiryFailed = true);
  }

  /// Cancels the sale and goes back to the order with the cart as it was,
  /// saying [notice] if there is one. True when the cancel failed in a way
  /// that keeps the cashier on this screen.
  Future<bool> _cancelKeepingOrder(
    PaymentViewModel payment, {
    String? notice,
  }) async {
    final catalog = context.read<CatalogViewModel>();
    final auth = context.read<AuthViewModel>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final cancelled = await payment.cancel();
    if (!mounted) return false;

    if (cancelled) {
      // Back to the order screen, which is still underneath this one.
      navigator.pop();
      if (notice != null) {
        messenger.showSnackBar(SnackBar(content: Text(notice)));
      }

      // Re-check the stock before the cashier edits against it. The numbers
      // the catalogue is holding were read before this sale was rung up, and
      // loadMenuItems() clamps every cart line to what the kitchen can
      // actually sell. The pop goes first so a dead server cannot hold the
      // cashier on the QR screen for the ten-second timeout.
      await catalog.loadMenuItems();

      final failure = catalog.errorMessage;
      if (failure != null) {
        final stale = 'Stok di layar mungkin sudah usang: $failure';
        // As in _endSale: one line with both facts, not a second SnackBar
        // queued behind the notice.
        if (notice != null) messenger.removeCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(notice == null ? stale : '$notice $stale'),
          ),
        );
      }
      return false;
    }

    final message = payment.errorMessage;
    if (message == null) return false;

    // A dead token cannot edit an order any more than it can pay for one.
    if (payment.errorStatusCode == 401) {
      _endSession(auth, navigator, messenger, message);
      return false;
    }

    // The same 409 Batal gets, and it means the same thing: the sale is no
    // longer pending, so the server has already paid it or already cancelled
    // it. There is no order left to edit, so close the sale out instead of
    // keeping the order - editing a sale whose money is already in is how a
    // till ends the day short.
    if (payment.errorStatusCode == 409) {
      await _endSale(catalog, navigator, messenger, message);
      return false;
    }

    messenger.showSnackBar(SnackBar(content: Text(message)));
    return true;
  }

  /// The sale is over, however it ended: empty the cart, reload the stock it
  /// used up, and go back to the catalogue with [message].
  ///
  /// The pop comes before the reload so a dead server cannot hold the cashier
  /// on this screen for the ten seconds the request takes to time out.
  ///
  /// popUntil, not pop: a finished sale lands the cashier on the order screen,
  /// the first route, whatever else may be stacked above it.
  Future<void> _endSale(
    CatalogViewModel catalog,
    NavigatorState navigator,
    ScaffoldMessengerState messenger,
    String message,
  ) async {
    navigator.popUntil((route) => route.isFirst);
    messenger.showSnackBar(SnackBar(content: Text(message)));

    await catalog.finishSale();

    // The reload can fail, and the catalogue only shows its own error message
    // when the grid is empty. Without this the cashier is returned to a
    // catalogue still showing PRE-SALE stock with nothing saying the numbers
    // can no longer be confirmed, and keeps selling against them. Same
    // SnackBar, same reason as home_view.dart's _refresh().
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

/// The time left to pay: large digits over a bar that empties.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.secondsLeft, this.trailing});

  final int secondsLeft;

  /// Shown beside the digits.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hurry = secondsLeft < _warningSeconds;
    final minutes = '${secondsLeft ~/ 60}'.padLeft(2, '0');
    final seconds = '${secondsLeft % 60}'.padLeft(2, '0');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Waktu pembayaran', style: textTheme.titleSmall),
                  Text(
                    '$minutes:$seconds',
                    key: const Key('countdown-text'),
                    style: textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: hurry ? AppColors.warning : AppColors.accentText,
                      // Equal-width digits, so the time does not jitter.
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          key: const Key('countdown-bar'),
          value: secondsLeft / PaymentViewModel.countdownSeconds,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          // Set here: the theme draws progress in the text colour. The dark
          // track is what lets the pale accent show.
          color: hurry ? AppColors.warning : AppColors.accent,
          backgroundColor: AppColors.sidebar,
        ),
      ],
    );
  }
}

/// The picture the student scans, with what to tell them.
class _QrCode extends StatelessWidget {
  const _QrCode({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Minta siswa scan QR berikut',
          textAlign: TextAlign.center,
          style: textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        Card(
          color: AppColors.card,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(_qrPadding),
            child: Image.asset(
              'assets/qr_dummy.png',
              width: size,
              height: size,
              // Without a fit the picture is never drawn above its own size.
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'QR contoh — nominal tidak ikut di dalam QR.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// The lines of the sale. A long order scrolls inside this box, so it never
/// pushes the buttons down the page.
class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.items});

  final List<TransactionItem> items;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: AppColors.card,
      margin: EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 176),
        child: ListView.builder(
          // The page around it scrolls too; this list keeps its own position.
          primary: false,
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                        Text(
                          '${item.quantity} × ${formatRupiah(item.price)}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(formatRupiah(item.subtotal)),
                ],
              ),
            );
          },
        ),
      ),
    );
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
