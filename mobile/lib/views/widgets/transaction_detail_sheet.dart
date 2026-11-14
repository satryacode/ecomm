import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/transaction.dart';

/// One sale in full. A Transaction holds a list of TransactionItem: this is
/// the one-to-many relation from the JSON, drawn as one row per item.
class TransactionDetailSheet extends StatelessWidget {
  const TransactionDetailSheet({super.key, required this.transaction});

  final Transaction transaction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              // paidAt! is safe only because the history endpoint returns
              // paid transactions exclusively, and a paid transaction always
              // has a paid_at.
              '#${transaction.id.toString().padLeft(4, '0')}  '
              '${formatTime(transaction.paidAt!.toLocal())}',
              style: textTheme.titleLarge,
            ),
            const Divider(height: 24),
            for (final item in transaction.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: textTheme.titleMedium),
                          Text('${item.quantity} × ${formatRupiah(item.price)}'),
                        ],
                      ),
                    ),
                    Text(formatRupiah(item.subtotal)),
                  ],
                ),
              ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total', style: textTheme.titleMedium),
                Text(formatRupiah(transaction.total),
                    style: textTheme.titleMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
