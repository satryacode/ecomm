import 'package:material_ui/material_ui.dart';

import '../../format.dart';

/// The strip pinned to the bottom of the catalogue: what is in the cart.
class CartBar extends StatelessWidget {
  const CartBar({
    super.key,
    required this.itemCount,
    required this.total,
    required this.onTap,
  });

  final int itemCount;
  final int total;

  /// Null makes the bar inert, which is how an empty cart is shown.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = itemCount > 0 && onTap != null;
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: enabled ? scheme.primary : Colors.grey.shade300,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: enabled ? scheme.onPrimary : Colors.black45,
              ),
              child: Row(
                children: [
                  Expanded(child: Text('$itemCount item')),
                  Expanded(
                    child: Text(formatRupiah(total), textAlign: TextAlign.center),
                  ),
                  const Expanded(
                    child: Text('Lihat Keranjang', textAlign: TextAlign.right),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
