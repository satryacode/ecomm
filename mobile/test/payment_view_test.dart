import 'dart:async';
import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';
import 'package:kantin_pos/views/home_view.dart';
import 'package:kantin_pos/views/login_view.dart';
import 'package:kantin_pos/views/payment_view.dart';
import 'package:kantin_pos/views/widgets/menu_card.dart';
import 'package:kantin_pos/views/widgets/order_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _jsonHeaders = {'content-type': 'application/json'};

final _menuJson = jsonEncode({
  'data': [
    {
      'id': 1,
      'name': 'Nasi Goreng',
      'category': 'food',
      'price': 10000,
      'stock': 15,
    },
  ],
});

/// The same catalogue after someone sold Nasi Goreng down to 1.
final _menuStockOneJson = jsonEncode({
  'data': [
    {
      'id': 1,
      'name': 'Nasi Goreng',
      'category': 'food',
      'price': 10000,
      'stock': 1,
    },
  ],
});

final _loginJson = jsonEncode({
  'token': '1|testtoken',
  'user': {'id': 1, 'name': 'Kasir Kantin', 'username': 'kasir'},
});

/// What the backend answers from both complete() and cancel() once the sale
/// is no longer pending (TransactionController::notPendingResponse).
final _notPendingJson = jsonEncode({
  'message': 'Transaksi ini sudah selesai dibayar.',
});

/// The server's answer to a successful Selesai: the sale is now paid.
final _paidJson = jsonEncode({
  'data': {
    'id': 8,
    'status': 'paid',
    'total': 23000,
    'paid_at': '2026-11-14T21:10:30+07:00',
    'items': [],
  },
});

/// The server's answer to a successful Batal or Ubah pesanan: the sale is
/// recorded as failed and kept, and stock was never touched.
final _cancelledJson = jsonEncode({
  'data': {
    'id': 8,
    'status': 'failed',
    'total': 23000,
    'paid_at': null,
    'items': [],
  },
});

/// What the backend answers when the token is gone, for example after a
/// migrate:fresh --seed under a running app.
final _unauthenticatedJson = jsonEncode({'message': 'Unauthenticated.'});

/// The server's answer to Bayar: the sale the payment screen is opened for.
final _pendingJson = jsonEncode({
  'data': {
    'id': 8,
    'status': 'pending',
    'total': 23000,
    'paid_at': null,
    'items': [],
  },
});

/// A pending sale with [count] different lines, for the order summary.
String _pendingWithLinesJson(int count) {
  return jsonEncode({
    'data': {
      'id': 8,
      'status': 'pending',
      'total': count * 2000,
      'paid_at': null,
      'items': [
        for (var i = 1; i <= count; i++)
          {
            'menu_item_id': i,
            'name': 'Menu $i',
            'quantity': 2,
            'price': 1000,
            'subtotal': 2000,
          },
      ],
    },
  });
}

/// Bayar always creates the sale, answering [pendingJson]; [answer] decides
/// everything else.
ApiService _api(
  FutureOr<http.Response> Function(String path) answer, {
  String? pendingJson,
}) {
  return ApiService(client: MockClient((request) async {
    final path = request.url.path;
    if (request.method == 'POST' && path.endsWith('/transactions')) {
      return http.Response(
        pendingJson ?? _pendingJson,
        201,
        headers: _jsonHeaders,
      );
    }
    return answer(path);
  }));
}

/// main.dart's provider tree and its login/order screen home swap, so a test
/// can see the app fall back to the login screen.
Widget _app(ApiService api, AuthViewModel auth, CatalogViewModel catalog) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider<AuthViewModel>.value(value: auth),
      ChangeNotifierProvider<CatalogViewModel>.value(value: catalog),
    ],
    child: MaterialApp(
      home: Consumer<AuthViewModel>(
        builder: (context, auth, _) =>
            auth.isLoggedIn ? const HomeView() : const LoginView(),
      ),
    ),
  );
}

/// Logs in, taps Nasi Goreng [quantity] times and presses the order panel's
/// Bayar, the way the cashier gets to the payment screen. The order screen
/// stays underneath: that is what "Ubah pesanan" pops back to.
Future<void> _openPayment(
  WidgetTester tester,
  ApiService api,
  AuthViewModel auth,
  CatalogViewModel catalog, {
  int quantity = 1,
  // Wide enough for the three columns, and only 600 tall so the payment
  // screen's three buttons are still exercised on a short window.
  Size size = const Size(1280, 600),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  await auth.login('kasir', 'kasir123');
  await tester.pumpWidget(_app(api, auth, catalog));
  await tester.pumpAndSettle();

  for (var i = 0; i < quantity; i++) {
    await tester.tap(find.widgetWithText(MenuCard, 'Nasi Goreng'));
    await tester.pumpAndSettle();
  }
  expect(catalog.cartItemCount, quantity);

  await tester.tap(_inPanel(find.text('Bayar')));
  await tester.pumpAndSettle();
  expect(find.byType(PaymentView), findsOneWidget);
}

Finder _inPanel(Finder finder) {
  return find.descendant(of: find.byType(OrderPanel), matching: finder);
}

/// Opens the payment screen for a sale of [lines] lines on a [size] window.
Future<void> _openLayout(
  WidgetTester tester, {
  required Size size,
  int lines = 2,
}) async {
  final api = _api((path) {
    if (path.endsWith('/login')) {
      return http.Response(_loginJson, 200, headers: _jsonHeaders);
    }
    if (path.endsWith('/menu-items')) {
      return http.Response(_menuJson, 200, headers: _jsonHeaders);
    }
    return http.Response('{}', 500, headers: _jsonHeaders);
  }, pendingJson: _pendingWithLinesJson(lines));

  await _openPayment(
    tester,
    api,
    AuthViewModel(api),
    CatalogViewModel(api),
    size: size,
  );
}

http.Response _ok(String body) {
  return http.Response(body, 200, headers: _jsonHeaders);
}

/// A server for the countdown tests: it counts what reaches it, numbers the
/// sales from 8, and lets a test choose how cancel, complete and the menu
/// answer.
class _Server {
  int sales = 0;
  int menuLoads = 0;

  /// The path of every cancel request, in order.
  final List<String> cancels = [];

  FutureOr<http.Response> Function() onCancel = () => _ok(_cancelledJson);
  FutureOr<http.Response> Function() onComplete = () => _ok(_paidJson);
  http.Response Function() onMenu = () => _ok(_menuJson);

  /// Lines in the pending sale, for the order summary.
  int lines = 0;

  late final ApiService api = ApiService(client: MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/login')) return _ok(_loginJson);
    if (path.endsWith('/menu-items')) {
      menuLoads++;
      return onMenu();
    }
    if (path.endsWith('/cancel')) {
      cancels.add(path);
      return onCancel();
    }
    if (path.endsWith('/complete')) return onComplete();
    if (request.method == 'POST' && path.endsWith('/transactions')) {
      final sale = jsonDecode(_pendingWithLinesJson(lines)) as Map;
      (sale['data'] as Map)['id'] = 8 + sales++;
      return http.Response(jsonEncode(sale), 201, headers: _jsonHeaders);
    }
    return http.Response('{}', 500, headers: _jsonHeaders);
  }));

  late final AuthViewModel auth = AuthViewModel(api);
  late final CatalogViewModel catalog = CatalogViewModel(api);

  /// Opens the payment screen, with one Nasi Goreng in the cart. The clock
  /// has just started: less than a second of it has passed.
  Future<void> openPayment(
    WidgetTester tester, {
    Size size = const Size(1280, 800),
  }) {
    return _openPayment(tester, api, auth, catalog, size: size);
  }
}

Never _noConnection() => throw http.ClientException('no connection');

const _expiredNotice = 'Waktu pembayaran habis. Pesanan masih tersimpan.';
const _oneInCart = 'Rp10.000 × 1  =  Rp10.000';

final _countdownText = find.byKey(const Key('countdown-text'));
final _countdownBar = find.byKey(const Key('countdown-bar'));
final _retry = find.widgetWithText(OutlinedButton, 'Coba lagi');

String _clock(WidgetTester tester) {
  return tester.widget<Text>(_countdownText).data!;
}

/// Lets [seconds] pass on the payment screen, then lets the screen settle.
Future<void> _wait(WidgetTester tester, int seconds) async {
  await tester.pump(Duration(seconds: seconds));
  await tester.pumpAndSettle();
}

bool _isEnabled(WidgetTester tester, Finder button) {
  return tester.widget<ButtonStyleButton>(button).onPressed != null;
}

final _qr = find.byType(Image);
final _selesai = find.widgetWithText(FilledButton, 'Selesai');
final _ubah = find.widgetWithText(OutlinedButton, 'Ubah pesanan');
final _batal = find.widgetWithText(OutlinedButton, 'Batal');

void main() {
  testWidgets('Ubah pesanan returns to the order with its lines still in it',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/cancel')) {
        return http.Response(_cancelledJson, 200, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    // The student asked for one more item, or the cashier mis-typed the
    // quantity. The sale on the server is recorded as failed - the money
    // trail keeps it - but the cart survives, because re-entering the whole
    // order is the thing this button exists to avoid.
    await tester.tap(find.text('Ubah pesanan'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text('Rp10.000 × 1  =  Rp10.000')), findsOneWidget);
    expect(catalog.cartItemCount, 1);
  });

  testWidgets('Ubah pesanan re-checks the stock and clamps the order to it',
      (tester) async {
    var menuCalls = 0;
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        menuCalls++;
        // Someone sold the kitchen down to 1 while this sale sat on the QR
        // screen, so an order of 2 can no longer be filled.
        return http.Response(
          menuCalls == 1 ? _menuJson : _menuStockOneJson,
          200,
          headers: _jsonHeaders,
        );
      }
      if (path.endsWith('/cancel')) {
        return http.Response(_cancelledJson, 200, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog, quantity: 2);

    await tester.tap(find.text('Ubah pesanan'));
    await tester.pumpAndSettle();

    // This is the "re-check the stock" half of the button. Without the
    // reload the cashier would edit an order against the stale numbers the
    // catalogue was holding, and only find out at Selesai.
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text('Rp10.000 × 1  =  Rp10.000')), findsOneWidget);
    expect(catalog.cartItemCount, 1);
  });

  testWidgets('a 409 on Ubah pesanan closes the sale, it does not keep the order',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/cancel')) {
        return http.Response(_notPendingJson, 409, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    // The student had already paid. Letting the cashier edit an order whose
    // money is in means a cash difference at closing time, so the sale is
    // closed out and the cart is emptied - the opposite of the normal
    // Ubah pesanan path.
    await tester.tap(find.text('Ubah pesanan'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text('Keranjang masih kosong.')), findsOneWidget);
    expect(find.text('Transaksi ini sudah selesai dibayar.'), findsOneWidget);
    expect(catalog.cartItemCount, 0);
  });

  testWidgets('a 401 on Ubah pesanan falls back to the login screen',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/cancel')) {
        return http.Response(_unauthenticatedJson, 401, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    // A dead token cannot edit an order any more than it can pay for one,
    // and this screen still has no back button of its own.
    await tester.tap(find.text('Ubah pesanan'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(HomeView), findsNothing);
    expect(find.byType(LoginView), findsOneWidget);
    expect(auth.isLoggedIn, isFalse);
    expect(api.token, isNull);
  });

  testWidgets('a non-409 failure on Ubah pesanan keeps the payment screen',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/cancel')) {
        return http.Response('{"message":"boom"}', 500, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    // The cancel never landed, so the sale may well still be `pending` on the
    // server. Going back to the order would strand it AND let the cashier ring
    // a second sale for the same food. Only a 409 - which can only mean the
    // sale is already over - may leave this screen.
    await tester.tap(find.text('Ubah pesanan'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsOneWidget);
    expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
    expect(catalog.cartItemCount, 1);
  });

  testWidgets('a 409 on Batal ends the sale and returns to the order screen',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/cancel')) {
        return http.Response(_notPendingJson, 409, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    // cancel() answers 409 only when the sale is no longer pending, so the
    // sale is already over on the server. Staying here would trap the
    // cashier: there is no back arrow and no back gesture, and Selesai
    // answers 409 for the same reason.
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text('Keranjang masih kosong.')), findsOneWidget);
    expect(find.text('Transaksi ini sudah selesai dibayar.'), findsOneWidget);
    expect(catalog.cartItemCount, 0);
  });

  testWidgets('a completed sale whose reload fails says the stock is stale',
      (tester) async {
    var menuCalls = 0;
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        menuCalls++;
        // The first load fills the catalogue; the reload after the sale
        // happens with the server already gone.
        if (menuCalls == 1) {
          return http.Response(_menuJson, 200, headers: _jsonHeaders);
        }
        return http.Response('{"message":"boom"}', 500, headers: _jsonHeaders);
      }
      if (path.endsWith('/complete')) {
        return http.Response(_paidJson, 200, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();

    // Back on the catalogue, which is still showing pre-sale stock. The
    // cashier has to be told, or they keep selling against numbers the app
    // can no longer confirm.
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text('Keranjang masih kosong.')), findsOneWidget);
    expect(catalog.cartItemCount, 0);
    // Both facts in one SnackBar. Showing only the failure would leave the
    // cashier unsure whether the sale went through; showing only the outcome
    // is the bug this test exists for.
    expect(find.textContaining('Transaksi selesai.'), findsOneWidget);
    expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
  });

  testWidgets('a non-409 failure on Batal keeps the payment screen',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/cancel')) {
        return http.Response('{"message":"boom"}', 500, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    // This is what makes the 409 escape a decision rather than an accident. A
    // 500 or a dead network may well have left the sale `pending` on the
    // server, so leaving would strand it and throw the cart away. Only the
    // 409 - which can only mean the sale is already over - may close this
    // screen. Without this test, "pop on any error" would pass just as well.
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsOneWidget);
    expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
    expect(catalog.cartItemCount, 1);
  });

  testWidgets('a 401 on Selesai falls back to the login screen',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/complete')) {
        return http.Response(_unauthenticatedJson, 401, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    // A dead token cannot be retried, and this screen has no way out, so the
    // session has to end and the login screen has to come back.
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(LoginView), findsOneWidget);
    expect(auth.isLoggedIn, isFalse);
    // The dead token must not survive into the next login, or the first
    // request after logging in again would carry it and fail the same way.
    expect(api.token, isNull);
    expect(
      find.text('Sesi Anda sudah berakhir. Silakan login lagi.'),
      findsOneWidget,
    );
  });

  testWidgets('a 401 on Batal falls back to the login screen too',
      (tester) async {
    final api = _api((path) {
      if (path.endsWith('/login')) {
        return http.Response(_loginJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/menu-items')) {
        return http.Response(_menuJson, 200, headers: _jsonHeaders);
      }
      if (path.endsWith('/cancel')) {
        return http.Response(_unauthenticatedJson, 401, headers: _jsonHeaders);
      }
      return http.Response('{}', 500, headers: _jsonHeaders);
    });
    final auth = AuthViewModel(api);
    final catalog = CatalogViewModel(api);

    await _openPayment(tester, api, auth, catalog);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(LoginView), findsOneWidget);
    expect(auth.isLoggedIn, isFalse);
    expect(api.token, isNull);
  });

  testWidgets('landscape puts the QR on the left and the actions on the right',
      (tester) async {
    await _openLayout(tester, size: const Size(1280, 800));

    final qr = tester.getRect(_qr);
    final selesai = tester.getRect(_selesai);
    expect(qr.center.dx, lessThan(selesai.center.dx));
    expect(qr.right, lessThan(selesai.left));
    expect(qr.width, greaterThan(400));
    expect(qr.height, qr.width);
    // Drawn up to that size, not left at the picture's own 290 pixels.
    expect(tester.widget<Image>(_qr).fit, BoxFit.contain);

    // The total and the lines sit with the buttons, above Selesai.
    for (final finder in [
      find.text('Rp4.000'),
      find.text('Menu 1'),
      find.text('Menu 2'),
    ]) {
      final rect = tester.getRect(finder);
      expect(rect.left, greaterThan(qr.right));
      expect(rect.bottom, lessThan(selesai.top));
    }
    expect(find.text('2 × Rp1.000'), findsNWidgets(2));

    for (final button in [_selesai, _ubah, _batal]) {
      expect(button.hitTestable(), findsOneWidget);
    }
  });

  testWidgets('Selesai is the large accent button above the other two',
      (tester) async {
    await _openLayout(tester, size: const Size(1280, 800));

    final selesai = tester.getRect(_selesai);
    final ubah = tester.getRect(_ubah);
    final batal = tester.getRect(_batal);
    expect(ubah.center.dy, batal.center.dy);
    expect(ubah.right, lessThan(batal.left));
    expect(ubah.top, greaterThan(selesai.bottom));
    expect(selesai.height, greaterThan(ubah.height));
    expect(ubah.left, selesai.left);
    expect(batal.right, selesai.right);

    final fill = tester.widget<Material>(
      find.descendant(of: _selesai, matching: find.byType(Material)),
    );
    expect(fill.color, AppColors.accent);
    Color? colorOf(String label) => tester
        .renderObject<RenderParagraph>(find.text(label))
        .text
        .style!
        .color;
    expect(colorOf('Selesai'), AppColors.onAccent);
    expect(colorOf('Batal'), AppColors.danger);
  });

  for (final size in const [Size(1280, 800), Size(1024, 640)]) {
    testWidgets(
        'a long order keeps all three buttons on screen at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await _openLayout(tester, size: size, lines: 25);

      expect(tester.takeException(), isNull);
      // Only the lines scroll: nothing has to be scrolled to reach a button.
      for (final button in [_selesai, _ubah, _batal]) {
        expect(button.hitTestable(), findsOneWidget);
      }

      await tester.scrollUntilVisible(
        find.text('Menu 25'),
        100,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('Menu 25').hitTestable(), findsOneWidget);
      expect(_selesai.hitTestable(), findsOneWidget);
    });
  }

  // The app supports 1024 and wider, but this screen has no back button: a
  // narrower or shorter window must still leave every button reachable.
  for (final size in const [Size(800, 600), Size(1024, 360)]) {
    testWidgets(
        'every button can be reached at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await _openLayout(tester, size: const Size(1280, 800), lines: 25);
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      for (final button in [_selesai, _ubah, _batal]) {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(button.hitTestable(), findsOneWidget);
      }
    });
  }

  testWidgets('below 1024 wide the actions move under the QR', (tester) async {
    await _openLayout(tester, size: const Size(1280, 800));
    tester.view.physicalSize = const Size(1023, 800);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(_qr).bottom,
      lessThan(tester.getRect(_selesai).top),
    );
  });

  testWidgets('the countdown starts at 01:00 and drops with each second',
      (tester) async {
    final server = _Server();
    await server.openPayment(tester);

    expect(find.text('Waktu pembayaran'), findsOneWidget);
    expect(_clock(tester), '01:00');
    LinearProgressIndicator bar() =>
        tester.widget<LinearProgressIndicator>(_countdownBar);
    expect(bar().value, 1);
    expect(
      tester.getRect(_countdownBar).top,
      greaterThanOrEqualTo(tester.getRect(_countdownText).bottom),
    );

    await tester.pump(const Duration(seconds: 1));

    expect(_clock(tester), '00:59');
    expect(bar().value, 59 / 60);
  });

  testWidgets('the countdown turns to the warning colour under 15 seconds',
      (tester) async {
    final server = _Server();
    await server.openPayment(tester);
    Color? textColor() => tester.widget<Text>(_countdownText).style!.color;
    Color? barColor() =>
        tester.widget<LinearProgressIndicator>(_countdownBar).color;

    await tester.pump(const Duration(seconds: 44));
    expect(_clock(tester), '00:16');
    expect(textColor(), AppColors.accentText);
    expect(barColor(), AppColors.accent);

    await tester.pump(const Duration(seconds: 1));
    expect(_clock(tester), '00:15');
    expect(textColor(), AppColors.accentText);
    expect(barColor(), AppColors.accent);

    await tester.pump(const Duration(seconds: 1));
    expect(_clock(tester), '00:14');
    expect(textColor(), AppColors.warning);
    expect(barColor(), AppColors.warning);
  });

  testWidgets('an expired sale is cancelled and the order is kept',
      (tester) async {
    final server = _Server();
    await server.openPayment(tester);
    expect(server.menuLoads, 1);

    await _wait(tester, 60);

    expect(server.cancels, hasLength(1));
    expect(server.cancels.single, endsWith('/transactions/8/cancel'));
    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text(_oneInCart)), findsOneWidget);
    expect(server.catalog.cartItemCount, 1);
    expect(find.text(_expiredNotice), findsOneWidget);
    expect(server.menuLoads, 2);
  });

  testWidgets('Bayar after an expiry claims a new transaction', (tester) async {
    final server = _Server();
    await server.openPayment(tester);
    await _wait(tester, 60);

    await tester.tap(_inPanel(find.text('Bayar')));
    await tester.pumpAndSettle();

    expect(server.sales, 2);
    expect(
      tester.widget<PaymentView>(find.byType(PaymentView)).transaction.id,
      9,
    );
    // The new sale has a clock of its own.
    expect(_clock(tester), '01:00');
    expect(_retry, findsNothing);
  });

  testWidgets('an expiry that cannot cancel stays and offers Coba lagi',
      (tester) async {
    final server = _Server()..onCancel = _noConnection;
    await server.openPayment(tester);
    expect(_retry, findsNothing);

    await _wait(tester, 60);

    expect(server.cancels, hasLength(1));
    expect(find.byType(PaymentView), findsOneWidget);
    expect(find.byType(HomeView), findsNothing);
    expect(_clock(tester), '00:00');
    expect(_retry.hitTestable(), findsOneWidget);
    expect(find.textContaining('Tidak bisa terhubung'), findsOneWidget);
    expect(find.text(_expiredNotice), findsNothing);
    expect(_isEnabled(tester, _selesai), isFalse);
    expect(_isEnabled(tester, _ubah), isTrue);
    expect(_isEnabled(tester, _batal), isTrue);

    server.onCancel = () => _ok(_cancelledJson);
    await tester.tap(_retry);
    await tester.pumpAndSettle();

    expect(server.cancels, hasLength(2));
    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text(_oneInCart)), findsOneWidget);
    // Not queued behind the message about the first attempt.
    expect(find.text(_expiredNotice), findsOneWidget);
    expect(server.menuLoads, 2);
  });

  testWidgets('a retry that fails again can be retried once more',
      (tester) async {
    final server = _Server()..onCancel = _noConnection;
    await server.openPayment(tester);
    await _wait(tester, 60);

    final answer = Completer<http.Response>();
    server.onCancel = () => answer.future;
    await tester.tap(_retry);
    await tester.pump();

    // While the retry is on its way its button spins and nothing else may be
    // pressed. The label is gone, so it is found as the first outlined button.
    final retryButton = find.byType(OutlinedButton).first;
    expect(
      find.descendant(
        of: retryButton,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(_isEnabled(tester, retryButton), isFalse);
    expect(_isEnabled(tester, _selesai), isFalse);
    expect(_isEnabled(tester, _ubah), isFalse);
    expect(_isEnabled(tester, _batal), isFalse);

    answer.complete(
      http.Response('{"message":"boom"}', 500, headers: _jsonHeaders),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PaymentView), findsOneWidget);
    expect(_clock(tester), '00:00');
    expect(_isEnabled(tester, _retry), isTrue);
    expect(_isEnabled(tester, _selesai), isFalse);
    // The clock is dead: only the cashier sends another request.
    await _wait(tester, 120);
    expect(server.cancels, hasLength(2));
  });

  testWidgets('the screen shows it is busy while the expiry cancels',
      (tester) async {
    final answer = Completer<http.Response>();
    final server = _Server()..onCancel = () => answer.future;
    await server.openPayment(tester);

    await tester.pump(const Duration(seconds: 60));

    expect(_clock(tester), '00:00');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(_retry, findsNothing);
    expect(_isEnabled(tester, _selesai), isFalse);
    expect(_isEnabled(tester, _ubah), isFalse);
    expect(_isEnabled(tester, _batal), isFalse);

    answer.complete(_ok(_cancelledJson));
    await tester.pumpAndSettle();
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('a 401 at expiry ends the session, with no Coba lagi',
      (tester) async {
    final server = _Server()
      ..onCancel = () =>
          http.Response(_unauthenticatedJson, 401, headers: _jsonHeaders);
    await server.openPayment(tester);

    await _wait(tester, 60);

    expect(server.cancels, hasLength(1));
    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(LoginView), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
    expect(server.auth.isLoggedIn, isFalse);
    expect(server.api.token, isNull);
    expect(
      find.text('Sesi Anda sudah berakhir. Silakan login lagi.'),
      findsOneWidget,
    );
  });

  testWidgets('a 409 at expiry closes the sale, as Batal does', (tester) async {
    final server = _Server()
      ..onCancel =
          () => http.Response(_notPendingJson, 409, headers: _jsonHeaders);
    await server.openPayment(tester);

    await _wait(tester, 60);

    expect(find.byType(PaymentView), findsNothing);
    expect(find.byType(HomeView), findsOneWidget);
    expect(_inPanel(find.text('Keranjang masih kosong.')), findsOneWidget);
    expect(find.text('Transaksi ini sudah selesai dibayar.'), findsOneWidget);
    expect(server.catalog.cartItemCount, 0);
  });

  testWidgets('an expiry whose reload fails says why and that stock is stale',
      (tester) async {
    final server = _Server();
    await server.openPayment(tester);
    server.onMenu =
        () => http.Response('{"message":"boom"}', 500, headers: _jsonHeaders);

    await _wait(tester, 60);

    expect(find.byType(HomeView), findsOneWidget);
    expect(server.catalog.cartItemCount, 1);
    // Both facts in the one SnackBar on screen.
    expect(
      find.textContaining('$_expiredNotice Stok di layar mungkin sudah usang'),
      findsOneWidget,
    );
  });

  testWidgets('Selesai stops the clock while its request is on its way',
      (tester) async {
    final answer = Completer<http.Response>();
    final server = _Server()..onComplete = () => answer.future;
    await server.openPayment(tester);

    await tester.pump(const Duration(seconds: 55));
    await tester.tap(_selesai);
    // Past the sixtieth second, inside the request's ten-second timeout.
    await tester.pump(const Duration(seconds: 8));

    expect(server.cancels, isEmpty);
    expect(find.byType(PaymentView), findsOneWidget);
    expect(_clock(tester), '00:05');

    answer.complete(_ok(_paidJson));
    await tester.pumpAndSettle();

    expect(server.cancels, isEmpty);
    expect(find.byType(HomeView), findsOneWidget);
    expect(find.text('Transaksi selesai.'), findsOneWidget);
    expect(server.catalog.cartItemCount, 0);
  });

  testWidgets('the clock does not expire a sale behind a dialog',
      (tester) async {
    final server = _Server()
      ..onComplete = () => http.Response(
            '{"message":"Stok Nasi Goreng tidak cukup."}',
            409,
            headers: _jsonHeaders,
          );
    await server.openPayment(tester);

    await tester.tap(_selesai);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await _wait(tester, 120);

    expect(server.cancels, isEmpty);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    await tester.tap(_batal);
    await tester.pumpAndSettle();

    expect(server.cancels, hasLength(1));
    expect(find.byType(HomeView), findsOneWidget);
    expect(find.text('Transaksi dibatalkan.'), findsOneWidget);
  });

  testWidgets('leaving the payment screen stops the clock', (tester) async {
    final server = _Server();
    await server.openPayment(tester);

    await tester.tap(_ubah);
    await tester.pumpAndSettle();
    await _wait(tester, 120);

    // The test framework also fails this test if a timer is left pending.
    expect(server.cancels, hasLength(1));
    expect(find.byType(HomeView), findsOneWidget);
    expect(find.text(_expiredNotice), findsNothing);
    expect(server.catalog.cartItemCount, 1);
  });

  testWidgets('resizing the window does not restart the clock', (tester) async {
    final server = _Server();
    await server.openPayment(tester);

    await tester.pump(const Duration(seconds: 30));
    final before = _clock(tester);
    expect(before, '00:30');

    // pump() lets no time pass, so only the layout can change the clock.
    tester.view.physicalSize = const Size(800, 600);
    await tester.pump();
    expect(_clock(tester), before);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pump();
    expect(_clock(tester), before);

    await _wait(tester, 30);
    expect(server.cancels, hasLength(1));
    expect(find.byType(HomeView), findsOneWidget);
  });

  for (final size in const [Size(1280, 800), Size(1024, 640)]) {
    testWidgets(
        'the countdown, Coba lagi and the buttons are all on screen at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final server = _Server()
        ..lines = 25
        ..onCancel = _noConnection;
      await server.openPayment(tester, size: size);
      final selesaiBefore = tester.getRect(_selesai);

      await _wait(tester, 60);
      // Let the error SnackBar, which lies over the foot of the page, leave.
      await _wait(tester, 5);

      expect(tester.takeException(), isNull);
      for (final finder in [
        _countdownText,
        _countdownBar,
        _retry,
        _selesai,
        _ubah,
        _batal,
      ]) {
        expect(finder.hitTestable(), findsOneWidget);
      }
      // Whole, not only their middles: nothing needs scrolling.
      expect(tester.getRect(_batal).bottom, lessThanOrEqualTo(size.height));
      expect(
        tester.getRect(_countdownText).top,
        greaterThan(tester.getRect(find.byType(AppBar)).bottom),
      );
      // Coba lagi appearing moves nothing under the cashier's finger.
      expect(tester.getRect(_selesai), selesaiBefore);
    });
  }
}
