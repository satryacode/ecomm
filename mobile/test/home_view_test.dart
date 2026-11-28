import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';
import 'package:kantin_pos/views/history_view.dart';
import 'package:kantin_pos/views/home_view.dart';
import 'package:kantin_pos/views/payment_view.dart';
import 'package:kantin_pos/views/widgets/app_shell.dart';
import 'package:kantin_pos/views/widgets/menu_card.dart';
import 'package:kantin_pos/views/widgets/menu_image.dart';
import 'package:kantin_pos/views/widgets/order_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _jsonHeaders = {'content-type': 'application/json'};

Map<String, Object> _item(
  int id,
  String name, {
  String category = 'food',
  int price = 10000,
  int stock = 15,
}) {
  return {
    'id': id,
    'name': name,
    'category': category,
    'price': price,
    'stock': stock,
  };
}

String _menu(List<Map<String, Object>> items) => jsonEncode({'data': items});

final _menuJson = _menu([
  _item(1, 'Nasi Goreng'),
  _item(2, 'Es Teh Manis', category: 'drink', price: 3000, stock: 40),
]);

/// The server's answer about sale 8, in the given state.
String _saleJson(String status) {
  return jsonEncode({
    'data': {
      'id': 8,
      'status': status,
      'total': 10000,
      'paid_at': status == 'paid' ? '2026-11-14T21:10:30+07:00' : null,
      'items': <Object>[],
    },
  });
}

http.Response _ok(String body, [int status = 200]) {
  return http.Response(body, status, headers: _jsonHeaders);
}

http.Response _boom() => _ok('{"message":"boom"}', 500);

ApiService _api(FutureOr<http.Response> Function(http.Request) answer) {
  return ApiService(client: MockClient((request) async => answer(request)));
}

/// A server that only knows the menu.
ApiService _menuApi([String? menu]) => _api((_) => _ok(menu ?? _menuJson));

/// The working screen inside the same provider tree main.dart builds: the view
/// model lives ABOVE MaterialApp, which is what makes the first load happen
/// while listeners already exist.
Widget _app(ApiService api, {AuthViewModel? auth}) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider(create: (_) => auth ?? AuthViewModel(api)),
      ChangeNotifierProvider(create: (_) => CatalogViewModel(api)),
    ],
    child: MaterialApp(theme: buildAppTheme(), home: const HomeView()),
  );
}

/// The reference tablet, unless a test asks for another width.
void _setSurface(WidgetTester tester, [double width = 1280]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.reset);
}

Future<void> _open(
  WidgetTester tester,
  ApiService api, {
  double width = 1280,
  AuthViewModel? auth,
}) async {
  _setSurface(tester, width);
  await tester.pumpWidget(_app(api, auth: auth));
  await tester.pumpAndSettle();
}

CatalogViewModel _catalog(WidgetTester tester) {
  return tester.element(find.byType(HomeView)).read<CatalogViewModel>();
}

Finder _card(String name) => find.widgetWithText(MenuCard, name);

Finder _inPanel(Finder finder) {
  return find.descendant(of: find.byType(OrderPanel), matching: finder);
}

final Finder _payButton = _inPanel(find.byType(FilledButton));

bool _refreshEnabled(WidgetTester tester) {
  final button = find.ancestor(
    of: find.byTooltip('Muat ulang'),
    matching: find.byType(IconButton),
  );
  return tester.widget<IconButton>(button).onPressed != null;
}

/// A SnackBar is up, inside the content column, and neither the total nor Bayar
/// is under it.
void _expectSnackBarClearOfPanel(
  WidgetTester tester, {
  required String total,
  double width = 1280,
}) {
  expect(find.byType(SnackBar), findsOneWidget);
  final snackBar = tester.getRect(find.byType(SnackBar));
  expect(snackBar.height, greaterThan(0));
  expect(snackBar.left, greaterThanOrEqualTo(200));
  expect(snackBar.right, lessThanOrEqualTo(width - 320));

  // Last: with one line in the order, its price can read the same as the total.
  final amount = _inPanel(find.text(total)).last;
  expect(amount.hitTestable(), findsOneWidget);
  expect(_payButton.hitTestable(), findsOneWidget);
  expect(snackBar.overlaps(tester.getRect(amount)), isFalse);
  expect(snackBar.overlaps(tester.getRect(_payButton)), isFalse);
}

void main() {
  testWidgets('opening the catalogue does not throw during the first build', (
    tester,
  ) async {
    _setSurface(tester);

    await tester.pumpWidget(_app(_menuApi()));

    // The regression this pins: the screen used to call loadMenuItems()
    // straight from initState, which notifies listeners while Flutter is
    // still building. Flutter reports that as "setState() or
    // markNeedsBuild() called during build". It is caught by the framework,
    // so the catalogue still appears and every view model test still passes
    // — the only evidence is a red exception on every single app start.
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the catalogue shows what the server returned', (tester) async {
    await _open(tester, _menuApi());

    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Sisa 15'), findsOneWidget);
    expect(find.text('Rp10.000'), findsOneWidget);
  });

  testWidgets('four columns at 1280', (tester) async {
    await _open(
      tester,
      _menuApi(_menu([for (var i = 1; i <= 8; i++) _item(i, 'Menu $i')])),
    );

    double top(int i) => tester.getTopLeft(_card('Menu $i')).dy;

    expect([top(2), top(3), top(4)], everyElement(top(1)));
    expect(top(5), greaterThan(top(1)));
  });

  testWidgets('cards keep a 4:3 photo and nothing overflows at any width', (
    tester,
  ) async {
    const longName = 'Nasi Ayam Geprek Spesial Sambal Matah Level Lima';
    await _open(
      tester,
      _menuApi(
        _menu([
          _item(1, longName),
          _item(2, '$longName Habis', stock: 0),
          for (var i = 3; i <= 8; i++) _item(i, 'Menu $i'),
        ]),
      ),
    );

    // 1151 is about where a fourth column first fits, so the cards are at
    // their narrowest there.
    const widths = <double>[
      1024,
      1100,
      1150,
      1151,
      1152,
      1280,
      1353,
      1354,
      1920,
    ];
    for (final width in widths) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'width $width');
      final photos = find.byType(MenuImage);
      expect(photos, findsAtLeastNWidgets(3), reason: 'width $width');
      for (var i = 0; i < photos.evaluate().length; i++) {
        final size = tester.getSize(photos.at(i));
        expect(
          size.height,
          closeTo(size.width * 3 / 4, 0.5),
          reason: 'width $width, photo $i is $size',
        );
      }
    }
  });

  testWidgets('Makanan and Minuman switch the grid', (tester) async {
    await _open(tester, _menuApi());

    expect(_card('Nasi Goreng'), findsOneWidget);
    expect(_card('Es Teh Manis'), findsNothing);

    await tester.tap(find.text('Minuman'));
    await tester.pumpAndSettle();

    expect(_card('Nasi Goreng'), findsNothing);
    expect(_card('Es Teh Manis'), findsOneWidget);

    await tester.tap(find.text('Makanan'));
    await tester.pumpAndSettle();

    expect(_card('Nasi Goreng'), findsOneWidget);
    expect(_card('Es Teh Manis'), findsNothing);
  });

  testWidgets('tapping a card adds it to the order beside the catalogue', (
    tester,
  ) async {
    await _open(tester, _menuApi());

    await tester.tap(_card('Nasi Goreng'));
    await tester.tap(_card('Nasi Goreng'));
    await tester.pumpAndSettle();

    expect(_inPanel(find.text('Rp10.000 × 2  =  Rp20.000')), findsOneWidget);
    // The badge on the card.
    expect(
      find.descendant(of: _card('Nasi Goreng'), matching: find.text('2')),
      findsOneWidget,
    );
  });

  testWidgets('the first load shows a spinner and blocks Muat ulang', (
    tester,
  ) async {
    _setSurface(tester);
    final response = Completer<http.Response>();
    await tester.pumpWidget(_app(_api((_) => response.future)));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(_refreshEnabled(tester), isFalse);

    response.complete(_ok(_menuJson));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(_refreshEnabled(tester), isTrue);
    expect(_card('Nasi Goreng'), findsOneWidget);
  });

  testWidgets('a failed first load offers Coba lagi, which loads', (
    tester,
  ) async {
    var calls = 0;
    await _open(tester, _api((_) => ++calls == 1 ? _boom() : _ok(_menuJson)));

    expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
    // The message is already where the grid would be.
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Server sedang bermasalah'), findsNothing);
    expect(_card('Nasi Goreng'), findsOneWidget);
  });

  testWidgets('Muat ulang shows the stock the server has now', (tester) async {
    var calls = 0;
    await _open(
      tester,
      _api(
        (_) => _ok(
          ++calls == 1 ? _menuJson : _menu([_item(1, 'Nasi Goreng', stock: 7)]),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Muat ulang'));
    await tester.pumpAndSettle();

    expect(find.text('Sisa 7'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a failed Muat ulang with nothing on screen says so in place', (
    tester,
  ) async {
    await _open(tester, _api((_) => _boom()));

    await tester.tap(find.byTooltip('Muat ulang'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  for (final width in <double>[1024, 1280]) {
    testWidgets('a failed Muat ulang keeps the grid, with a SnackBar clear of '
        'Bayar, at $width', (tester) async {
      var calls = 0;
      await _open(
        tester,
        _api((_) => ++calls == 1 ? _ok(_menuJson) : _boom()),
        width: width,
      );
      await tester.tap(_card('Nasi Goreng'));

      await tester.tap(find.byTooltip('Muat ulang'));
      await tester.pumpAndSettle();

      expect(_card('Nasi Goreng'), findsOneWidget);
      expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
      _expectSnackBarClearOfPanel(tester, total: 'Rp10.000', width: width);
    });

    testWidgets('a refused Bayar keeps the order, with a SnackBar clear of '
        'it, at $width', (tester) async {
      var sales = 0;
      await _open(
        tester,
        _api((request) {
          if (request.method != 'POST') return _ok(_menuJson);
          sales++;
          return _boom();
        }),
        width: width,
      );
      await tester.tap(_card('Nasi Goreng'));
      await tester.pump();

      await tester.tap(_payButton);
      await tester.pumpAndSettle();

      expect(find.byType(PaymentView), findsNothing);
      expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
      expect(_catalog(tester).cartItemCount, 1);
      _expectSnackBarClearOfPanel(tester, total: 'Rp10.000', width: width);

      // Bayar still works with the message up.
      await tester.tap(_payButton);
      await tester.pumpAndSettle();
      expect(sales, 2);
    });
  }

  testWidgets('Bayar claims the sale and opens the payment screen', (
    tester,
  ) async {
    final posted = <Object?>[];
    await _open(
      tester,
      _api((request) {
        if (request.method != 'POST') return _ok(_menuJson);
        posted.add(jsonDecode(request.body));
        return _ok(_saleJson('pending'), 201);
      }),
    );
    await tester.tap(_card('Nasi Goreng'));
    await tester.pump();

    await tester.tap(_payButton);
    await tester.pumpAndSettle();

    expect(posted, [
      {
        'items': [
          {'menu_item_id': 1, 'quantity': 1},
        ],
      },
    ]);
    final payment = tester.widget<PaymentView>(find.byType(PaymentView));
    expect(payment.transaction.id, 8);
    expect(find.byType(SnackBar), findsNothing);
  });

  // The sale is what the cart held when Bayar was pressed. Anything changed
  // after that would be dropped when Selesai empties the cart.
  for (final accepted in [true, false]) {
    final outcome = accepted ? 'is accepted' : 'fails';
    testWidgets('the order cannot change while Bayar is in flight, and can '
        'again once it $outcome', (tester) async {
      final response = Completer<http.Response>();
      Object? posted;
      await _open(
        tester,
        _api((request) {
          if (request.method != 'POST') {
            return _ok(
              _menu([_item(1, 'Nasi Goreng'), _item(3, 'Mie Goreng')]),
            );
          }
          if (request.url.path.endsWith('/cancel')) {
            return _ok(_saleJson('failed'));
          }
          posted = (jsonDecode(request.body) as Map)['items'];
          return response.future;
        }),
      );
      // Held from here: the finder cannot reach it under the payment screen.
      final catalog = _catalog(tester);
      List<Object?> cart() => [for (final line in catalog.cart) line.toJson()];
      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        // Not pumpAndSettle: the spinner on Bayar never settles.
        await tester.pump();
      }

      await tap(_card('Nasi Goreng'));
      await tap(_card('Nasi Goreng'));
      await tap(_payButton);
      expect(_catalog(tester).isSubmitting, isTrue);
      final sent = [
        {'menu_item_id': 1, 'quantity': 2},
      ];
      expect(posted, sent);

      // One more of a line already there, a new line, then + and -.
      for (final finder in [
        _card('Nasi Goreng'),
        _card('Mie Goreng'),
        find.byTooltip('Tambah'),
        find.byTooltip('Kurangi'),
      ]) {
        await tap(finder);
        expect(cart(), sent, reason: '$finder');
      }

      response.complete(accepted ? _ok(_saleJson('pending'), 201) : _boom());
      await tester.pumpAndSettle();
      expect(cart(), sent);
      if (accepted) {
        await tester.tap(find.text('Ubah pesanan'));
        await tester.pumpAndSettle();
      }

      Future<void> expectQuantity(Finder finder, int quantity) async {
        await tap(finder);
        expect(_catalog(tester).cartItemCount, quantity, reason: '$finder');
      }

      await expectQuantity(_card('Nasi Goreng'), 3);
      await expectQuantity(find.byTooltip('Tambah'), 4);
      await expectQuantity(find.byTooltip('Kurangi'), 3);
      await expectQuantity(_card('Mie Goreng'), 4);
    });
  }

  testWidgets('the SnackBar after a finished sale stays clear of the panel', (
    tester,
  ) async {
    await _open(
      tester,
      _api((request) {
        if (request.method != 'POST') return _ok(_menuJson);
        if (request.url.path.endsWith('/complete')) {
          return _ok(_saleJson('paid'));
        }
        return _ok(_saleJson('pending'), 201);
      }),
    );
    await tester.tap(_card('Nasi Goreng'));
    await tester.pump();
    await tester.tap(_payButton);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsNothing);
    expect(find.text('Transaksi selesai.'), findsOneWidget);
    _expectSnackBarClearOfPanel(tester, total: 'Rp0');
  });

  testWidgets(
    'the stale stock SnackBar after Ubah pesanan leaves Bayar usable',
    (tester) async {
      var menuCalls = 0;
      var sales = 0;
      await _open(
        tester,
        _api((request) {
          if (request.method != 'POST') {
            return ++menuCalls == 1 ? _ok(_menuJson) : _boom();
          }
          if (request.url.path.endsWith('/cancel')) {
            return _ok(_saleJson('failed'));
          }
          sales++;
          return _ok(_saleJson('pending'), 201);
        }),
        width: 1024,
      );
      await tester.tap(_card('Nasi Goreng'));
      await tester.pump();
      await tester.tap(_payButton);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ubah pesanan'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Stok di layar mungkin sudah usang'),
        findsOneWidget,
      );
      _expectSnackBarClearOfPanel(tester, total: 'Rp10.000', width: 1024);

      await tester.tap(_payButton);
      await tester.pumpAndSettle();
      expect(sales, 2);
    },
  );

  // Review Focus 5.
  testWidgets('shrinking the window and back keeps category and order', (
    tester,
  ) async {
    var menuCalls = 0;
    await _open(
      tester,
      _api((_) {
        menuCalls++;
        return _ok(_menuJson);
      }),
    );
    await tester.tap(find.text('Minuman'));
    await tester.pumpAndSettle();
    await tester.tap(_card('Es Teh Manis'));
    await tester.tap(_card('Es Teh Manis'));
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1000, 800);
    await tester.pumpAndSettle();

    expect(find.textContaining('Layar terlalu sempit'), findsOneWidget);
    expect(find.byType(MenuCard), findsNothing);
    expect(find.byType(OrderPanel), findsNothing);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_card('Es Teh Manis'), findsOneWidget);
    expect(_card('Nasi Goreng'), findsNothing);
    expect(_inPanel(find.text('Rp3.000 × 2  =  Rp6.000')), findsOneWidget);
    expect(_catalog(tester).cartItemCount, 2);
    // Coming back is not a fresh visit.
    expect(menuCalls, 1);
  });

  testWidgets('resizing while a SnackBar is up does not break', (tester) async {
    var calls = 0;
    await _open(tester, _api((_) => ++calls == 1 ? _ok(_menuJson) : _boom()));
    await tester.tap(find.byTooltip('Muat ulang'));
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1000, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SnackBar), findsOneWidget);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    _expectSnackBarClearOfPanel(tester, total: 'Rp0');
  });

  testWidgets('Riwayat opens the history and Back returns to the catalogue', (
    tester,
  ) async {
    await _open(
      tester,
      _api(
        (request) => request.url.path.endsWith('/transactions')
            ? _boom()
            : _ok(_menuJson),
      ),
    );

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryView), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(HistoryView), findsNothing);
    expect(_card('Nasi Goreng'), findsOneWidget);
    expect(
      tester.widget<AppShell>(find.byType(AppShell)).section,
      AppSection.katalog,
    );
  });

  testWidgets('the sidebar names the cashier and Keluar logs out', (
    tester,
  ) async {
    final api = _api((request) {
      if (request.url.path.endsWith('/login')) {
        return _ok(
          jsonEncode({
            'token': '1|testtoken',
            'user': {'id': 1, 'name': 'Siti Aminah', 'username': 'kasir'},
          }),
        );
      }
      return _ok(_menuJson);
    });
    final auth = AuthViewModel(api);
    await auth.login('kasir', 'kasir123');
    await _open(tester, api, auth: auth);
    expect(find.text('Siti Aminah'), findsOneWidget);

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(auth.isLoggedIn, isFalse);
    expect(api.token, isNull);
  });
}
