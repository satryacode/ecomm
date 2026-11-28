// Every working screen, at every supported window size, with data chosen to be
// awkward to fit. A RenderFlex that overflows reports an exception, so "no
// exception" is what "the layout holds" means here.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';
import 'package:kantin_pos/views/home_view.dart';
import 'package:kantin_pos/views/payment_view.dart';
import 'package:kantin_pos/views/widgets/menu_card.dart';
import 'package:kantin_pos/views/widgets/order_panel.dart';
import 'package:kantin_pos/views/widgets/transaction_detail_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _widths = <double>[1024, 1100, 1280, 1440, 1920];
const _heights = <double>[640, 800];

const _longName = 'Nasi Ayam Geprek Sambal Matah Level Lima Porsi Jumbo';

/// 22 items, 12 food and 10 drinks, as the seeder has. The long name and the
/// sold-out item come first in each half, so they are built without scrolling.
final List<Map<String, Object?>> _items = [
  for (var id = 1; id <= 22; id++)
    {
      'id': id,
      'name': switch (id) {
        1 || 13 => '$_longName $id',
        _ => 'Menu $id',
      },
      'category': id <= 12 ? 'food' : 'drink',
      // Large enough that the order total is a long string.
      'price': 1250000,
      'stock': switch (id) {
        2 || 14 => 0, // sold out
        3 || 15 => 4, // running low
        _ => 99,
      },
      // Odd ids have a photo address. flutter_test answers it with a 400, so
      // both the failed photo and the missing one are on screen.
      'image_url': id.isOdd
          ? 'http://localhost:8000/images/menu/$id.jpg'
          : null,
    },
];

/// The lines of one large sale, the first with the long name.
final List<Map<String, Object>> _saleLines = [
  for (var i = 1; i <= 22; i++)
    {
      'menu_item_id': i,
      'name': i == 1 ? _longName : 'Menu $i',
      'quantity': 99,
      'price': 1250000,
      'subtotal': 123750000,
    },
];

Map<String, Object?> _sale(int id, String status) {
  return {
    'id': id,
    'status': status,
    'total': 2722500000,
    'paid_at': status == 'paid' ? '2026-11-14T10:30:00+07:00' : null,
    'items': _saleLines,
  };
}

http.Response _json(Object body, [int status = 200]) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

/// Knows every endpoint the sweep reaches. Cancel always fails, so an expired
/// sale stays on the payment screen with Coba lagi showing.
Future<http.Response> _answer(http.Request request) async {
  final path = request.url.path;

  if (path.endsWith('/login')) {
    return _json({
      'token': '1|testtoken',
      'user': {
        'id': 1,
        'name': 'Kasir Kantin Bernama Sangat Panjang Sekali',
        'username': 'kasir',
      },
    });
  }
  if (path.endsWith('/menu-items')) return _json({'data': _items});
  if (path.endsWith('/cancel')) return _json({'message': 'boom'}, 500);
  if (request.method == 'POST' && path.endsWith('/transactions')) {
    return _json({'data': _sale(8, 'pending')}, 201);
  }
  if (path.endsWith('/transactions')) {
    return _json({
      'data': {
        'date': '2026-11-14',
        'total_income': 32670000000,
        'transaction_count': 12,
        'transactions': [for (var i = 1; i <= 12; i++) _sale(1000 + i, 'paid')],
      },
    });
  }
  return _json({'message': 'unexpected $path'}, 500);
}

/// Logs in and shows the working screen in the provider tree main.dart builds.
Future<void> _open(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final api = ApiService(client: MockClient(_answer));
  final auth = AuthViewModel(api);
  await auth.login('kasir', 'kasir123');

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiService>.value(value: api),
        ChangeNotifierProvider<AuthViewModel>.value(value: auth),
        ChangeNotifierProvider(create: (_) => CatalogViewModel(api)),
      ],
      child: MaterialApp(theme: buildAppTheme(), home: const HomeView()),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectNoException(WidgetTester tester, String screen) {
  expect(tester.takeException(), isNull, reason: screen);
}

void main() {
  for (final width in _widths) {
    for (final height in _heights) {
      final size = Size(width, height);

      testWidgets('nothing overflows at ${width.toInt()}x${height.toInt()}', (
        tester,
      ) async {
        await _open(tester, size);
        expect(find.text('$_longName 1'), findsOneWidget);
        expect(find.text('Habis'), findsOneWidget);
        _expectNoException(tester, 'catalogue');

        // Three lines in the order: the long name, a low-stock item and one
        // more. The sold-out card between them ignores taps.
        final catalog = tester
            .element(find.byType(HomeView))
            .read<CatalogViewModel>();
        for (final item in [catalog.foods[0], catalog.foods[2]]) {
          await tester.tap(find.widgetWithText(MenuCard, item.name));
          await tester.pumpAndSettle();
        }
        catalog.addToCart(catalog.foods[3]);
        await tester.pumpAndSettle();
        expect(catalog.cart, hasLength(3));
        _expectNoException(tester, 'catalogue with an order');

        // The grids build lazily, so scroll to the end of both categories.
        for (final category in ['Makanan', 'Minuman']) {
          await tester.tap(find.text(category));
          await tester.pumpAndSettle();
          final items = category == 'Makanan' ? catalog.foods : catalog.drinks;
          await tester.scrollUntilVisible(
            find.widgetWithText(MenuCard, items.last.name),
            200,
            scrollable: find.descendant(
              of: find.byType(GridView),
              matching: find.byType(Scrollable),
            ),
          );
          await tester.pumpAndSettle();
          _expectNoException(tester, '$category grid');
        }

        await tester.tap(find.text('Riwayat'));
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsWidgets);
        _expectNoException(tester, 'history');

        await tester.tap(find.byType(ListTile).first);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(TransactionDetailPanel),
            matching: find.text(_longName),
          ),
          findsOneWidget,
        );
        _expectNoException(tester, 'history with a sale chosen');

        await tester.tap(find.text('Katalog'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(OrderPanel),
            matching: find.text('Bayar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PaymentView), findsOneWidget);
        _expectNoException(tester, 'payment');

        // The clock runs out and the cancel fails: Coba lagi and a SnackBar
        // join the screen.
        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();
        expect(find.text('Coba lagi'), findsOneWidget);
        expect(find.byType(SnackBar), findsOneWidget);
        _expectNoException(tester, 'expired payment');
      });
    }
  }

  for (final height in _heights) {
    testWidgets('1023x${height.toInt()} shows the narrow message', (
      tester,
    ) async {
      await _open(tester, Size(1023, height));

      expect(find.textContaining('Layar terlalu sempit'), findsOneWidget);
      expect(find.byType(MenuCard), findsNothing);
      expect(find.byType(OrderPanel), findsNothing);
      _expectNoException(tester, 'narrow message');
    });
  }
}
