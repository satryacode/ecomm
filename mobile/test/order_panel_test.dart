import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/models/menu_item.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';
import 'package:kantin_pos/views/widgets/order_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _nasiGoreng = MenuItem(
  id: 1,
  name: 'Nasi Goreng',
  category: 'food',
  price: 10000,
  stock: 15,
);
const _esTeh = MenuItem(
  id: 2,
  name: 'Es Teh Manis',
  category: 'drink',
  price: 3000,
  stock: 20,
);
const _scarce = MenuItem(
  id: 3,
  name: 'Soto',
  category: 'food',
  price: 12000,
  stock: 2,
);

const _panelKey = ValueKey('panel-under-test');

/// A view model whose server answers every request through [handler].
CatalogViewModel _viewModel([
  Future<http.Response> Function(http.Request)? handler,
]) {
  return CatalogViewModel(
    ApiService(
      client: MockClient(handler ?? (_) async => http.Response('', 500)),
    ),
  );
}

/// The panel at the width the shell gives it.
Future<void> _pumpPanel(
  WidgetTester tester,
  CatalogViewModel catalog, {
  VoidCallback? onPay,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1280, 800);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ChangeNotifierProvider<CatalogViewModel>.value(
      value: catalog,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              key: _panelKey,
              width: 320,
              height: 700,
              child: OrderPanel(onPay: onPay ?? () {}),
            ),
          ),
        ),
      ),
    ),
  );
}

final Finder _payButton = find.byType(FilledButton);

bool _payEnabled(WidgetTester tester) =>
    tester.widget<FilledButton>(_payButton).onPressed != null;

/// The - or + button of the only line on screen.
IconButton _stepper(WidgetTester tester, String tooltip) {
  return tester.widget<IconButton>(
    find.ancestor(
      of: find.byTooltip(tooltip),
      matching: find.byType(IconButton),
    ),
  );
}

void main() {
  testWidgets('an empty cart says so and cannot be paid', (tester) async {
    var pays = 0;

    await _pumpPanel(tester, _viewModel(), onPay: () => pays++);

    expect(find.text('Pesanan'), findsOneWidget);
    expect(find.text('Keranjang masih kosong.'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('Rp0'), findsOneWidget);
    expect(find.text('Bayar'), findsOneWidget);
    expect(_payEnabled(tester), isFalse);

    await tester.tap(_payButton);
    expect(pays, 0);
  });

  testWidgets('each line shows its name and the sum behind its subtotal', (
    tester,
  ) async {
    final catalog = _viewModel()
      ..addToCart(_nasiGoreng)
      ..addToCart(_nasiGoreng);

    await _pumpPanel(tester, catalog);

    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Rp10.000 × 2  =  Rp20.000'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Keranjang masih kosong.'), findsNothing);
  });

  testWidgets('the total covers every line', (tester) async {
    final catalog = _viewModel()
      ..addToCart(_nasiGoreng)
      ..addToCart(_esTeh)
      ..addToCart(_esTeh);

    await _pumpPanel(tester, catalog);

    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Es Teh Manis'), findsOneWidget);
    expect(find.text('Rp16.000'), findsOneWidget);
  });

  testWidgets('a line added later appears at once', (tester) async {
    final catalog = _viewModel();
    await _pumpPanel(tester, catalog);

    catalog.addToCart(_esTeh);
    await tester.pump();

    expect(find.text('Es Teh Manis'), findsOneWidget);
    expect(_payEnabled(tester), isTrue);
  });

  testWidgets('+ and - change the quantity and the total', (tester) async {
    final catalog = _viewModel()..addToCart(_nasiGoreng);
    await _pumpPanel(tester, catalog);

    await tester.tap(find.byTooltip('Tambah'));
    await tester.pump();
    expect(find.text('Rp10.000 × 2  =  Rp20.000'), findsOneWidget);
    expect(find.text('Rp20.000'), findsOneWidget);

    await tester.tap(find.byTooltip('Kurangi'));
    await tester.pump();
    expect(find.text('Rp10.000 × 1  =  Rp10.000'), findsOneWidget);
    expect(catalog.cartTotal, 10000);
  });

  testWidgets('- on the last one removes the line', (tester) async {
    final catalog = _viewModel()..addToCart(_nasiGoreng);
    await _pumpPanel(tester, catalog);

    await tester.tap(find.byTooltip('Kurangi'));
    await tester.pump();

    expect(find.text('Nasi Goreng'), findsNothing);
    expect(find.text('Keranjang masih kosong.'), findsOneWidget);
    expect(_payEnabled(tester), isFalse);
  });

  testWidgets('+ is disabled at the stock cap', (tester) async {
    final catalog = _viewModel()..addToCart(_scarce);
    await _pumpPanel(tester, catalog);
    expect(_stepper(tester, 'Tambah').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Tambah'));
    await tester.pump();

    expect(_stepper(tester, 'Tambah').onPressed, isNull);
    expect(_stepper(tester, 'Kurangi').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Kurangi'));
    await tester.pump();

    expect(_stepper(tester, 'Tambah').onPressed, isNotNull);
  });

  // The accent is a pale lime, which would all but vanish on the white panel.
  testWidgets('the - and + icons are not drawn in the accent', (tester) async {
    await _pumpPanel(tester, _viewModel()..addToCart(_nasiGoreng));

    for (final icon in [Icons.remove, Icons.add]) {
      final glyph = tester.widget<RichText>(
        find.descendant(of: find.byIcon(icon), matching: find.byType(RichText)),
      );
      expect(glyph.text.style!.color, AppColors.textSecondary);
    }
  });

  testWidgets('Bayar is a lime button that only calls onPay', (tester) async {
    var requests = 0;
    var pays = 0;
    final catalog = _viewModel((_) async {
      requests++;
      return http.Response('', 500);
    })..addToCart(_nasiGoreng);
    await _pumpPanel(tester, catalog, onPay: () => pays++);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    final fill = tester.widget<Material>(
      find.descendant(of: _payButton, matching: find.byType(Material)),
    );
    expect(fill.color, AppColors.accent);

    await tester.tap(_payButton);
    await tester.pumpAndSettle();

    expect(pays, 1);
    expect(requests, 0);
    expect(navigator.canPop(), isFalse);
    expect(catalog.cart, hasLength(1));
  });

  testWidgets('while submitting Bayar is disabled and shows a spinner', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final catalog = _viewModel((_) => response.future)..addToCart(_nasiGoreng);
    await _pumpPanel(tester, catalog);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    final checkout = catalog.checkout();
    await tester.pump();

    expect(_payEnabled(tester), isFalse);
    expect(
      find.descendant(
        of: _payButton,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(find.text('Bayar'), findsNothing);

    response.complete(http.Response('', 500));
    await checkout;
    await tester.pump();

    expect(_payEnabled(tester), isTrue);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  // Review Focus 3.
  testWidgets('25 lines scroll while the total and Bayar stay put', (
    tester,
  ) async {
    final catalog = _viewModel();
    for (var i = 1; i <= 25; i++) {
      catalog.addToCart(
        MenuItem(
          id: i,
          name: 'Menu $i',
          category: 'food',
          price: 1000,
          stock: 5,
        ),
      );
    }

    await _pumpPanel(tester, catalog);

    expect(tester.takeException(), isNull);
    final panel = tester.getRect(find.byKey(_panelKey));
    expect(panel.size, const Size(320, 700));
    final button = tester.getRect(_payButton);
    expect(panel.expandToInclude(button), panel);
    expect(find.text('Rp25.000').hitTestable(), findsOneWidget);
    expect(_payButton.hitTestable(), findsOneWidget);
    expect(find.text('Menu 25').hitTestable(), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Menu 25'),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();

    expect(find.text('Menu 25').hitTestable(), findsOneWidget);
    expect(tester.getRect(_payButton), button);
    expect(find.text('Rp25.000').hitTestable(), findsOneWidget);
  });

  testWidgets('a long name and a large total do not overflow', (tester) async {
    final catalog = _viewModel()
      ..addToCart(
        const MenuItem(
          id: 9,
          name: 'Nasi Ayam Geprek Spesial Level Lima Pakai Telur Mata Sapi',
          category: 'food',
          price: 999999999,
          stock: 1000,
        ),
      );

    await _pumpPanel(tester, catalog);

    expect(tester.takeException(), isNull);
    expect(find.text('Rp999.999.999'), findsOneWidget);
  });
}
