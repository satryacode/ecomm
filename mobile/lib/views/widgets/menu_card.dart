import 'package:material_ui/material_ui.dart';

import '../../format.dart';
import '../../models/menu_item.dart';
import '../../theme/app_theme.dart';
import 'menu_image.dart';

/// An item with this much stock or less is marked as running low.
const int lowStockThreshold = 5;

/// One tile in the catalogue grid: the photo on top, then name, price and
/// stock.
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
    final textTheme = Theme.of(context).textTheme;
    final soldOut = item.isSoldOut;
    final textColor = soldOut ? AppColors.textSecondary : AppColors.text;

    return Card(
      // The whole card is tinted when sold out: a dimmed placeholder alone is
      // hard to tell from a card in stock. Null keeps the theme's colour.
      color: soldOut ? AppColors.soldOutCard : null,
      // The grid already spaces the cards apart.
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // A null onTap makes the InkWell inert.
        onTap: soldOut ? null : onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Flexible: in a card too short for everything, the photo gives
            // up height and the text underneath stays readable.
            Flexible(
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MenuImage(url: item.imageUrl, soldOut: soldOut),
                    if (quantityInCart > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: AppColors.accent,
                          foregroundColor: AppColors.onAccent,
                          child: Text('$quantityInCart'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(color: textColor),
                  ),
                  Text(
                    formatRupiah(item.price),
                    maxLines: 1,
                    style: textTheme.titleMedium?.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _StockLine(stock: item.stock),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Sisa 15", in the warning colour when running low, or a loud "Habis".
class _StockLine extends StatelessWidget {
  const _StockLine({required this.stock});

  final int stock;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (stock == 0) {
      // One size up from the stock line: this is the thing not to miss.
      return Text(
        'Habis',
        maxLines: 1,
        style: textTheme.titleSmall?.copyWith(
          color: AppColors.danger,
          fontWeight: FontWeight.bold,
        ),
      );
    }

    final low = stock <= lowStockThreshold;

    return Text(
      'Sisa $stock',
      maxLines: 1,
      style: textTheme.bodySmall?.copyWith(
        color: low ? AppColors.warning : AppColors.textSecondary,
        fontWeight: low ? FontWeight.w600 : null,
      ),
    );
  }
}
