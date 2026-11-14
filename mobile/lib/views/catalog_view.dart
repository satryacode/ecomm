import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/menu_item.dart';
import '../viewmodels/auth_view_model.dart';
import '../viewmodels/catalog_view_model.dart';
import 'widgets/cart_bar.dart';
import 'widgets/menu_card.dart';

class CatalogView extends StatefulWidget {
  const CatalogView({super.key});

  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView> {
  @override
  void initState() {
    super.initState();
    context.read<CatalogViewModel>().loadMenuItems();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogViewModel>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kasir Kantin'),
          actions: [
            // The only way to see stock changed outside the app. Reloading
            // the browser page instead would drop the token and log out.
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang',
              onPressed: catalog.isLoading ? null : _refresh,
            ),
            IconButton(
              icon: const Icon(Icons.history),
              tooltip: 'Riwayat',
              onPressed: () => _open(const _HistoryPlaceholder()),
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Keluar',
              onPressed: () => context.read<AuthViewModel>().logout(),
            ),
          ],
          bottom: const TabBar(
            tabs: [Tab(text: 'Makanan'), Tab(text: 'Minuman')],
          ),
        ),
        body: _buildBody(catalog),
        bottomNavigationBar: CartBar(
          itemCount: catalog.cartItemCount,
          total: catalog.cartTotal,
          onTap: () => _open(const _CartPlaceholder()),
        ),
      ),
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

    return TabBarView(
      children: [
        _buildGrid(catalog, catalog.foods),
        _buildGrid(catalog, catalog.drinks),
      ],
    );
  }

  Widget _buildGrid(CatalogViewModel catalog, List<MenuItem> items) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        childAspectRatio: 0.95,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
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

  /// A failed refresh with items on screen keeps the grid and says so in a
  /// SnackBar. With an empty list, _buildBody shows the message instead.
  Future<void> _refresh() async {
    final catalog = context.read<CatalogViewModel>();
    await catalog.loadMenuItems();

    final hasItems = catalog.foods.isNotEmpty || catalog.drinks.isNotEmpty;
    if (mounted && catalog.errorMessage != null && hasItems) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(catalog.errorMessage!)),
      );
    }
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }
}

// Stand-ins until the real screens exist.
class _CartPlaceholder extends StatelessWidget {
  const _CartPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Keranjang')),
      body: const Center(child: Text('Keranjang menyusul')),
    );
  }
}

class _HistoryPlaceholder extends StatelessWidget {
  const _HistoryPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: const Center(child: Text('Riwayat menyusul')),
    );
  }
}
