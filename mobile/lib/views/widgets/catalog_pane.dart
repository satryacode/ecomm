import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/menu_item.dart';
import '../../viewmodels/catalog_view_model.dart';
import 'menu_card.dart';

/// The two halves of the menu the cashier switches between.
enum MenuCategory { makanan, minuman }

/// The content column of the working screen: the title, the category picker,
/// Muat ulang, and the grid of menu cards.
///
/// It holds no state of its own. The shell stops building it in a window that
/// is too narrow, so the chosen [category] is kept by the caller.
class CatalogPane extends StatelessWidget {
  const CatalogPane({
    super.key,
    required this.category,
    required this.onCategory,
    required this.onRefresh,
  });

  final MenuCategory category;
  final ValueChanged<MenuCategory> onCategory;

  /// Called by Muat ulang, which is disabled while the menu is loading.
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogViewModel>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Katalog',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              SegmentedButton<MenuCategory>(
                segments: const [
                  ButtonSegment(
                    value: MenuCategory.makanan,
                    label: Text('Makanan'),
                  ),
                  ButtonSegment(
                    value: MenuCategory.minuman,
                    label: Text('Minuman'),
                  ),
                ],
                selected: {category},
                onSelectionChanged: (selection) => onCategory(selection.single),
              ),
              const SizedBox(width: 8),
              // The only way to see stock changed outside the app. Reloading
              // the browser page instead would drop the token and log out.
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Muat ulang',
                onPressed: catalog.isLoading ? null : onRefresh,
              ),
            ],
          ),
        ),
        Expanded(child: _buildBody(catalog)),
      ],
    );
  }

  Widget _buildBody(CatalogViewModel catalog) {
    final isEmpty = catalog.foods.isEmpty && catalog.drinks.isEmpty;

    if (catalog.isLoading && isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (catalog.errorMessage != null && isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(catalog.errorMessage!),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: catalog.loadMenuItems,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    return _buildGrid(
      catalog,
      category == MenuCategory.makanan ? catalog.foods : catalog.drinks,
    );
  }

  Widget _buildGrid(CatalogViewModel catalog, List<MenuItem> items) {
    return GridView.builder(
      // One scroll position per category: switching starts at the top.
      key: ValueKey(category),
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 190,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        // Room for a 4:3 photo and the text under it in the narrowest card
        // this grid makes, about 142 wide. A ratio much above this squeezes
        // the photo there.
        childAspectRatio: 0.68,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return MenuCard(
          item: item,
          quantityInCart: catalog.quantityOf(item),
          onTap: () => catalog.addToCart(item),
        );
      },
    );
  }
}
