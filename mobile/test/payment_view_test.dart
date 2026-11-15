import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/models/transaction.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';
import 'package:kantin_pos/views/catalog_view.dart';
import 'package:kantin_pos/views/login_view.dart';
import 'package:kantin_pos/views/payment_view.dart';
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

/// What the backend answers when the token is gone, for example after a
/// migrate:fresh --seed under a running app.
final _unauthenticatedJson = jsonEncode({'message': 'Unauthenticated.'});

/// The sale the payment screen is opened for: created by the server, pending.
const _pending = Transaction(
  id: 8,
  status: 'pending',
  total: 23000,
  paidAt: null,
  items: [],
);

ApiService _api(http.Response Function(String path) answer) {
  return ApiService(client: MockClient((request) async => answer(request.url.path)));
}

/// main.dart's provider tree and its login/catalogue home swap, so a test can
/// see the app fall back to the login screen.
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
            auth.isLoggedIn ? const CatalogView() : const LoginView(),
      ),
    ),
  );
}

/// Logs in, puts one item in the cart, then pushes the payment screen on top
/// of the catalogue, which is where cart_view.dart puts it.
Future<void> _openPayment(
  WidgetTester tester,
  ApiService api,
  AuthViewModel auth,
  CatalogViewModel catalog,
) async {
  await auth.login('kasir', 'kasir123');
  await tester.pumpWidget(_app(api, auth, catalog));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Nasi Goreng'));
  await tester.pumpAndSettle();
  expect(catalog.cartItemCount, 1);

  Navigator.of(tester.element(find.byType(CatalogView))).push(
    MaterialPageRoute(builder: (_) => const PaymentView(transaction: _pending)),
  );
  await tester.pumpAndSettle();
  expect(find.byType(PaymentView), findsOneWidget);
}

void main() {
  testWidgets('a 409 on Batal ends the sale and returns to the catalogue',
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
    expect(find.byType(CatalogView), findsOneWidget);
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
    expect(find.byType(CatalogView), findsOneWidget);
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
}
