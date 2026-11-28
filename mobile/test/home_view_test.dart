import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/format.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';
import 'package:kantin_pos/views/home_view.dart';
import 'package:kantin_pos/views/payment_view.dart';
import 'package:kantin_pos/views/widgets/app_shell.dart';
import 'package:kantin_pos/views/widgets/history_pane.dart';
import 'package:kantin_pos/views/widgets/menu_card.dart';
import 'package:kantin_pos/views/widgets/menu_image.dart';
import 'package:kantin_pos/views/widgets/order_panel.dart';
import 'package:kantin_pos/views/widgets/transaction_detail_panel.dart';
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

/// A day of [count] sales, #1001 upwards, each of one item named after it.
String _historyJson([int count = 2]) {
  return jsonEncode({
    'data': {
      'date': '2026-11-14',
      'total_income': count * 7000,
      'transaction_count': count,
      'transactions': [
        for (var i = 1; i <= count; i++)
          {
            'id': 1000 + i,
            'status': 'paid',
            'total': 7000,
            'paid_at': '2026-11-14T10:30:00+07:00',
            'items': [
              {
                'menu_item_id': i,
                'name': 'Terjual $i',
                'quantity': 1,
                'price': 7000,
                'subtotal': 7000,
              },
            ],
          },
      ],
    },
  });
}

bool _isHistory(http.Request request) {
  return request.method == 'GET' && request.url.path.endsWith('/transactions');
}

Finder _sidebar(String label) {
  return find.descendant(
    of: find.byKey(const ValueKey('shell-sidebar')),
    matching: find.text(label),
  );
}

Finder _saleRow(int number) {
  return find.ancestor(
    of: find.textContaining('#${1000 + number}'),
    matching: find.byType(ListTile),
  );
}

Finder _inDetail(Finder finder) {
  return find.descendant(
    of: find.byType(TransactionDetailPanel),
    matching: finder,
  );
}

final Finder _noSelection = _inDetail(
  find.text('Pilih transaksi untuk melihat rinciannya.'),
);

AppSection _section(WidgetTester tester) {
  return tester.widget<AppShell>(find.byType(AppShell)).section;
}

/// Today as the history screen writes it, [days] away.
String _dayLabel([int days = 0]) {
  final now = DateTime.now();
  return formatDateIndonesian(DateTime(now.year, now.month, now.day + days));
}

final _loginJson = jsonEncode({
  'token': '1|testtoken',
  'user': {'id': 1, 'name': 'Siti Aminah', 'username': 'kasir'},
});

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

  testWidgets('Riwayat shows today inside the shell, and Katalog brings the '
      'order back', (tester) async {
    await _open(
      tester,
      _api(
        (request) => _ok(_isHistory(request) ? _historyJson() : _menuJson),
      ),
    );
    await tester.tap(find.text('Minuman'));
    await tester.pumpAndSettle();
    await tester.tap(_card('Es Teh Manis'));
    await tester.tap(_card('Es Teh Manis'));
    await tester.pumpAndSettle();

    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();

    expect(_section(tester), AppSection.riwayat);
    expect(find.text(_dayLabel()), findsOneWidget);
    expect(_noSelection, findsOneWidget);
    expect(find.byType(HistoryPane), findsOneWidget);
    expect(find.byType(MenuCard), findsNothing);
    expect(find.byType(OrderPanel), findsNothing);
    // A change of content, not a screen on top.
    final navigator = Navigator.of(tester.element(find.byType(HomeView)));
    expect(navigator.canPop(), isFalse);
    expect(tester.getSize(find.byType(TransactionDetailPanel)).width, 320);

    await tester.tap(_saleRow(2));
    await tester.pumpAndSettle();
    expect(_inDetail(find.text('Terjual 2')), findsOneWidget);
    expect(_saleRow(1).hitTestable(), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.tap(_sidebar('Katalog'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_section(tester), AppSection.katalog);
    expect(find.byType(HistoryPane), findsNothing);
    expect(find.byType(TransactionDetailPanel), findsNothing);
    expect(_card('Es Teh Manis'), findsOneWidget);
    expect(_inPanel(find.text('Rp3.000 × 2  =  Rp6.000')), findsOneWidget);
    expect(_catalog(tester).cartItemCount, 2);
  });

  // The order and the login are only in memory, so a Back that left the app
  // from Riwayat would lose both.
  testWidgets('Back on Riwayat shows Katalog with the order, and Back on '
      'Katalog is left to the system', (tester) async {
    var appExits = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') appExits++;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _open(
      tester,
      _api(
        (request) => _ok(_isHistory(request) ? _historyJson() : _menuJson),
      ),
    );
    await tester.tap(_card('Nasi Goreng'));
    await tester.tap(_card('Nasi Goreng'));
    await tester.pumpAndSettle();
    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(appExits, 0);
    expect(_section(tester), AppSection.katalog);
    expect(find.byType(HistoryPane), findsNothing);
    expect(_card('Nasi Goreng'), findsOneWidget);
    expect(_inPanel(find.text('Rp10.000 × 2  =  Rp20.000')), findsOneWidget);
    expect(_catalog(tester).cartItemCount, 2);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(appExits, 1);
  });

  testWidgets('every visit to Riwayat loads today again', (tester) async {
    final asked = <String>[];
    var menuCalls = 0;
    await _open(
      tester,
      _api((request) {
        if (!_isHistory(request)) {
          menuCalls++;
          return _ok(_menuJson);
        }
        asked.add(request.url.queryParameters['date']!);
        return _ok(_historyJson(asked.length));
      }),
    );
    // Not before it is asked for.
    expect(asked, isEmpty);

    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();
    expect(asked, [formatDateParam(DateTime.now())]);

    // Pressing it again is not another visit.
    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();
    expect(asked, hasLength(1));

    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pumpAndSettle();
    await tester.tap(_saleRow(1));
    await tester.pumpAndSettle();
    expect(find.text(_dayLabel(-1)), findsOneWidget);

    await tester.tap(_sidebar('Katalog'));
    await tester.pumpAndSettle();
    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();

    expect(asked, hasLength(3));
    expect(asked.last, asked.first);
    expect(find.text(_dayLabel()), findsOneWidget);
    expect(find.text('3 transaksi'), findsOneWidget);
    expect(_noSelection, findsOneWidget);
    // Going back and forth does not reload the menu.
    expect(menuCalls, 1);
  });

  // Review Focus 5, on the history side.
  testWidgets('shrinking the window and back keeps the date and the selected '
      'sale', (tester) async {
    var historyCalls = 0;
    await _open(
      tester,
      _api((request) {
        if (!_isHistory(request)) return _ok(_menuJson);
        historyCalls++;
        return _ok(_historyJson());
      }),
    );
    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pumpAndSettle();
    await tester.tap(_saleRow(2));
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1000, 800);
    await tester.pumpAndSettle();

    expect(find.textContaining('Layar terlalu sempit'), findsOneWidget);
    expect(find.byType(HistoryPane), findsNothing);
    expect(find.byType(TransactionDetailPanel), findsNothing);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_section(tester), AppSection.riwayat);
    expect(find.text(_dayLabel(-1)), findsOneWidget);
    expect(_inDetail(find.text('Terjual 2')), findsOneWidget);
    expect(tester.widget<ListTile>(_saleRow(2)).selected, isTrue);
    expect(historyCalls, 2);
  });

  // The history reports a dead token like any other failure, as it did when it
  // was a screen of its own.
  testWidgets('a 401 on Riwayat shows the message and Coba lagi', (
    tester,
  ) async {
    final api = _api((request) {
      if (request.url.path.endsWith('/login')) return _ok(_loginJson);
      if (_isHistory(request)) {
        return _ok('{"message":"Unauthenticated."}', 401);
      }
      return _ok(_menuJson);
    });
    final auth = AuthViewModel(api);
    await auth.login('kasir', 'kasir123');
    await _open(tester, api, auth: auth);

    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sesi Anda sudah berakhir'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(auth.isLoggedIn, isTrue);
  });

  testWidgets('leaving Riwayat while it is still loading raises nothing', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    await _open(
      tester,
      _api((request) {
        if (_isHistory(request)) return response.future;
        return _ok(_menuJson);
      }),
    );
    await tester.tap(_sidebar('Riwayat'));
    await tester.pump();

    await tester.tap(_sidebar('Katalog'));
    await tester.pumpAndSettle();
    response.complete(_ok(_historyJson()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_card('Nasi Goreng'), findsOneWidget);
  });

  testWidgets('the screen going away while Riwayat is loading raises nothing', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    await _open(
      tester,
      _api((request) {
        if (_isHistory(request)) return response.future;
        return _ok(_menuJson);
      }),
    );
    await tester.tap(_sidebar('Riwayat'));
    await tester.pump();

    // What main.dart does to HomeView on logout.
    await tester.pumpWidget(const SizedBox());
    response.complete(_ok(_historyJson()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  // The payment screen is pushed when the sale is accepted. Over Riwayat, Ubah
  // pesanan would bring the cashier back there instead of to the order.
  for (final accepted in [true, false]) {
    final outcome = accepted ? 'is accepted' : 'fails';
    testWidgets('Riwayat does nothing while Bayar is in flight, and opens once '
        'it $outcome', (tester) async {
      final response = Completer<http.Response>();
      var historyCalls = 0;
      await _open(
        tester,
        _api((request) {
          if (_isHistory(request)) {
            historyCalls++;
            return _ok(_historyJson());
          }
          if (request.method != 'POST') return _ok(_menuJson);
          if (request.url.path.endsWith('/cancel')) {
            return _ok(_saleJson('failed'));
          }
          return response.future;
        }),
      );
      await tester.tap(_card('Nasi Goreng'));
      await tester.pump();
      await tester.tap(_payButton);
      await tester.pump();

      await tester.tap(_sidebar('Riwayat'));
      // Not pumpAndSettle: the spinner on Bayar never settles.
      await tester.pump();

      expect(_section(tester), AppSection.katalog);
      expect(find.byType(HistoryPane), findsNothing);
      expect(historyCalls, 0);

      response.complete(accepted ? _ok(_saleJson('pending'), 201) : _boom());
      await tester.pumpAndSettle();
      if (accepted) {
        await tester.tap(find.text('Ubah pesanan'));
        await tester.pumpAndSettle();
        // Back on the order, where the cashier pressed Bayar.
        expect(find.byType(OrderPanel), findsOneWidget);
        expect(find.byType(HistoryPane), findsNothing);
      }

      await tester.tap(_sidebar('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryPane), findsOneWidget);
      expect(historyCalls, 1);
    });
  }

  testWidgets('a SnackBar on Riwayat leaves the date, the boxes and the detail '
      'clear, and the last sale reachable', (tester) async {
    var menuCalls = 0;
    await _open(
      tester,
      _api((request) {
        if (_isHistory(request)) return _ok(_historyJson(30));
        return ++menuCalls == 1 ? _ok(_menuJson) : _boom();
      }),
      width: 1024,
    );
    await tester.tap(_card('Nasi Goreng'));
    await tester.tap(find.byTooltip('Muat ulang'));
    await tester.pumpAndSettle();
    await tester.tap(_sidebar('Riwayat'));
    await tester.pumpAndSettle();
    await tester.tap(_saleRow(1));
    await tester.pumpAndSettle();

    final snackBar = tester.getRect(find.byType(SnackBar));
    expect(snackBar.left, greaterThanOrEqualTo(200));
    expect(snackBar.right, lessThanOrEqualTo(1024 - 320));
    for (final finder in [
      find.byTooltip('Hari sebelumnya'),
      find.byTooltip('Hari berikutnya'),
      find.text('Total Pemasukan'),
      find.text('Jumlah Transaksi'),
      _inDetail(find.text('Total')),
    ]) {
      expect(finder.hitTestable(), findsOneWidget, reason: '$finder');
      expect(
        snackBar.overlaps(tester.getRect(finder)),
        isFalse,
        reason: '$finder',
      );
    }

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    await tester.scrollUntilVisible(
      _saleRow(30),
      300,
      scrollable: find.descendant(
        of: find.byType(HistoryPane),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(_saleRow(30));
    await tester.pumpAndSettle();
    expect(_inDetail(find.text('Terjual 30')), findsOneWidget);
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

  // Logging out takes this screen away, and with it the only code that opens
  // the payment screen for the sale on its way: a pending sale nobody could
  // finish.
  for (final accepted in [true, false]) {
    final outcome = accepted ? 'is accepted' : 'fails';
    testWidgets('Keluar does nothing while Bayar is in flight, and logs out '
        'once it $outcome', (tester) async {
      final response = Completer<http.Response>();
      var logouts = 0;
      final api = _api((request) {
        if (request.url.path.endsWith('/login')) {
          return _ok(
            jsonEncode({
              'token': '1|testtoken',
              'user': {'id': 1, 'name': 'Siti Aminah', 'username': 'kasir'},
            }),
          );
        }
        if (request.url.path.endsWith('/logout')) {
          logouts++;
          return http.Response('', 204);
        }
        if (request.method != 'POST') return _ok(_menuJson);
        if (request.url.path.endsWith('/cancel')) {
          return _ok(_saleJson('failed'));
        }
        return response.future;
      });
      final auth = AuthViewModel(api);
      await auth.login('kasir', 'kasir123');
      await _open(tester, api, auth: auth);
      await tester.tap(_card('Nasi Goreng'));
      await tester.pump();
      await tester.tap(_payButton);
      await tester.pump();

      await tester.tap(find.text('Keluar'));
      // Not pumpAndSettle: the spinner on Bayar never settles.
      await tester.pump();

      expect(auth.isLoggedIn, isTrue);
      expect(api.token, isNotNull);
      expect(logouts, 0);

      response.complete(accepted ? _ok(_saleJson('pending'), 201) : _boom());
      await tester.pumpAndSettle();
      if (accepted) {
        expect(find.byType(PaymentView), findsOneWidget);
        await tester.tap(find.text('Ubah pesanan'));
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();

      expect(auth.isLoggedIn, isFalse);
      expect(api.token, isNull);
      expect(logouts, 1);
    });
  }
}
