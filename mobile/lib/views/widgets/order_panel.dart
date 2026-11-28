import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../format.dart';
import '../../models/cart_line.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/catalog_view_model.dart';

/// The order being built: its lines, which scroll, above the total and Bayar,
/// which stay where they are.
class OrderPanel extends StatelessWidget {
  const OrderPanel({super.key, required this.onPay});

  /// Called when Bayar is pressed. Checking out and opening the payment screen
  /// are the caller's job.
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogViewModel>();
    final textTheme = Theme.of(context).textTheme;
    final cart = catalog.cart;
    final canPay = cart.isNotEmpty && !catalog.isSubmitting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Pesanan', style: textTheme.titleLarge),
        ),
        Expanded(
          child: cart.isEmpty
              ? Center(
                  child: Text(
                    'Keranjang masih kosong.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: cart.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) => _OrderRow(line: cart[index]),
                ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('Total', style: textTheme.titleMedium),
                  const SizedBox(width: 12),
                  Expanded(
                    // A very large total shrinks rather than breaking in two.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        formatRupiah(catalog.cartTotal),
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: canPay ? onPay : null,
                child: catalog.isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Bayar'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<CatalogViewModel>();
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.menuItem.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                Text(
                  '${formatRupiah(line.menuItem.price)} × ${line.quantity}'
                  '  =  ${formatRupiah(line.subtotal)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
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
