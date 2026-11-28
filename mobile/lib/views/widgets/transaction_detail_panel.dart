import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/transaction.dart';
import '../../theme/app_theme.dart';

/// The right column of Riwayat: one sale in full, or a hint to pick one. The
/// rows scroll between the title and the total, which stay where they are.
///
/// A Transaction holds a list of TransactionItem: this is the one-to-many
/// relation from the JSON, drawn as one row per item.
class TransactionDetailPanel extends StatelessWidget {
  const TransactionDetailPanel({super.key, required this.transaction});

  /// A paid sale, as every sale in the history is. Null while none is chosen.
  final Transaction? transaction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final sale = transaction;

    if (sale == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Pilih transaksi untuk melihat rinciannya.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            formatTransactionTitle(sale),
            style: textTheme.titleLarge,
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            // One scroll position per sale: another one starts at its top.
            key: ValueKey(sale.id),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: sale.items.length,
            itemBuilder: (context, index) {
              final item = sale.items[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: textTheme.titleMedium),
                          Text(
                            '${item.quantity} × ${formatRupiah(item.price)}',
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
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Text('Total', style: textTheme.titleMedium),
              const SizedBox(width: 12),
              Expanded(
                // A very large total shrinks rather than overflowing.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    formatRupiah(sale.total),
                    style: textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
