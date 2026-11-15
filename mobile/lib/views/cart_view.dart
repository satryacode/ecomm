import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/cart_line.dart';
import '../viewmodels/catalog_view_model.dart';
import 'payment_view.dart';

class CartView extends StatelessWidget {
  const CartView({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Keranjang')),
      body: catalog.cart.isEmpty
          ? const Center(child: Text('Keranjang masih kosong.'))
          : ListView.separated(
              itemCount: catalog.cart.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) => _CartRow(line: catalog.cart[index]),
            ),
      bottomNavigationBar: _PayBar(catalog: catalog),
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<CatalogViewModel>();

    return ListTile(
      title: Text(line.menuItem.name),
      subtitle: Text(
        '${formatRupiah(line.menuItem.price)} × ${line.quantity}'
        '  =  ${formatRupiah(line.subtotal)}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove),
            tooltip: 'Kurangi',
            onPressed: () => catalog.decrease(line),
          ),
          Text('${line.quantity}'),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Tambah',
            // Show the stock cap; the ViewModel is what enforces it.
            onPressed: line.quantity >= line.menuItem.stock
                ? null
                : () => catalog.increase(line),
          ),
        ],
      ),
    );
  }
}

class _PayBar extends StatelessWidget {
  const _PayBar({required this.catalog});

  final CatalogViewModel catalog;

  @override
  Widget build(BuildContext context) {
    final canPay = catalog.cart.isNotEmpty && !catalog.isSubmitting;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total', style: Theme.of(context).textTheme.titleLarge),
                Text(
                  formatRupiah(catalog.cartTotal),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: canPay ? () => _pay(context) : null,
                child: catalog.isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Bayar'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pay(BuildContext context) async {
    // No context.read here: this widget already holds the view model in its
    // `catalog` field, and provider hands back the same instance either way.
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final transaction = await catalog.checkout();
    if (!context.mounted) return;

    if (transaction == null) {
      // No message means checkout was refused as a double press: nothing to show.
      final message = catalog.errorMessage;
      if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    // push, not pushReplacement: the cart stays underneath so "Ubah pesanan"
    // on the payment screen can come back to it with the order still in it.
    // Nothing else can reach it - PopScope(canPop: false) over there blocks
    // the back gesture and the browser's Back button, so the only way back to
    // this screen is that one button.
    navigator.push(
      MaterialPageRoute(builder: (_) => PaymentView(transaction: transaction)),
    );
  }
}
