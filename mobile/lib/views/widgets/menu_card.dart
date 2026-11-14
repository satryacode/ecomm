import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/menu_item.dart';

/// One tile in the catalogue grid.
class MenuCard extends StatelessWidget {
  const MenuCard({
    super.key,
    required this.item,
    required this.quantityInCart,
    required this.onTap,
  });

  final MenuItem item;
  final int quantityInCart;

  /// Called when the cashier taps the card. A sold-out card ignores it.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final soldOut = item.isSoldOut;
    final textColor = soldOut ? Colors.grey : null;

    return Card(
      color: soldOut ? Colors.grey.shade200 : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // A null onTap makes the InkWell inert.
        onTap: soldOut ? null : onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    item.isFood ? Icons.restaurant : Icons.local_drink,
                    size: 32,
                    color: textColor,
                  ),
                  const Spacer(),
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: textColor),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatRupiah(item.price),
                    style: TextStyle(color: textColor),
                  ),
                  Text(
                    soldOut ? 'Habis' : 'Sisa ${item.stock}',
                    style: TextStyle(
                      color: soldOut ? Colors.red : Colors.black54,
                      fontWeight: soldOut ? FontWeight.bold : null,
                    ),
                  ),
                ],
              ),
            ),
            if (quantityInCart > 0)
              Positioned(
                top: 8,
                right: 8,
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  child: Text('$quantityInCart'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
