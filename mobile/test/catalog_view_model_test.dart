import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/models/menu_item.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';

const _jsonHeaders = {'content-type': 'application/json'};

const _nasiGoreng = MenuItem(
    id: 1, name: 'Nasi Goreng', category: 'food', price: 10000, stock: 15);
const _esTeh = MenuItem(
    id: 2, name: 'Es Teh Manis', category: 'drink', price: 3000, stock: 20);

Map<String, Object> _row(
        int id, String name, String category, int price, int stock) =>
    {
      'id': id,
      'name': name,
      'category': category,
      'price': price,
      'stock': stock,
    };

String _menuJson(List<Map<String, Object>> items) =>
    jsonEncode({'data': items});

const _pendingTransaction =
    '{"data":{"id":7,"status":"pending","total":20000,"paid_at":null,'
    '"items":[{"menu_item_id":1,"name":"Nasi Goreng","quantity":2,'
    '"price":10000,"subtotal":20000}]}}';

/// A view model whose server answers every request through [handler].
CatalogViewModel _viewModel(
    Future<http.Response> Function(http.Request) handler) {
  return CatalogViewModel(ApiService(client: MockClient(handler)));
}

void main() {
  test('loadMenuItems splits the catalogue into the two tabs', () async {
    final catalog = _viewModel((request) async {
      return http.Response(
          _menuJson([
            _row(1, 'Nasi Goreng', 'food', 10000, 15),
            _row(2, 'Es Teh Manis', 'drink', 3000, 20),
          ]),
          200,
          headers: _jsonHeaders);
    });

    await catalog.loadMenuItems();

    expect(catalog.foods.length, 1);
    expect(catalog.drinks.length, 1);
    expect(catalog.foods.first.name, 'Nasi Goreng');
    expect(catalog.drinks.first.name, 'Es Teh Manis');
  });

  test('a sold-out item cannot enter the cart', () async {
    final catalog = _viewModel((request) async => http.Response('', 500));
    const soldOut = MenuItem(
        id: 3, name: 'Es Jeruk', category: 'drink', price: 4000, stock: 0);

    catalog.addToCart(soldOut);

    expect(catalog.cart, isEmpty);
  });

  test('the quantity stops at the available stock', () async {
    final catalog = _viewModel((request) async => http.Response('', 500));
    const scarce = MenuItem(
        id: 4, name: 'Soto', category: 'food', price: 12000, stock: 2);

    catalog.addToCart(scarce);
    catalog.addToCart(scarce);
    catalog.addToCart(scarce);

    expect(catalog.quantityOf(scarce), 2);
    expect(catalog.cartItemCount, 2);
    expect(catalog.cart.length, 1);
  });

  test('increase respects the cap and decrease removes the line at zero',
      () async {
    final catalog = _viewModel((request) async => http.Response('', 500));
    const scarce = MenuItem(
        id: 4, name: 'Soto', category: 'food', price: 12000, stock: 2);

    catalog.addToCart(scarce);
    final line = catalog.cart.first;

    catalog.increase(line);
    expect(line.quantity, 2);
    catalog.increase(line);
    expect(line.quantity, 2);

    catalog.decrease(line);
    expect(line.quantity, 1);
    catalog.decrease(line);
    expect(catalog.cart, isEmpty);
  });

  test('the cart bar numbers are the sum of the lines', () async {
    final catalog = _viewModel((request) async => http.Response('', 500));

    catalog.addToCart(_nasiGoreng);
    catalog.addToCart(_nasiGoreng);
    catalog.addToCart(_esTeh);

    expect(catalog.cartItemCount, 3);
    expect(catalog.cartTotal, 23000);
  });

  test(
      'a refresh clamps cart quantities to the server stock and drops sold-out lines',
      () async {
    var nasiStock = 15;
    var jerukStock = 5;
    final catalog = _viewModel((request) async {
      return http.Response(
          _menuJson([
            _row(1, 'Nasi Goreng', 'food', 10000, nasiStock),
            _row(2, 'Es Jeruk', 'drink', 4000, jerukStock),
          ]),
          200,
          headers: _jsonHeaders);
    });

    await catalog.loadMenuItems();
    final nasi = catalog.foods.first;
    final jeruk = catalog.drinks.first;
    for (var i = 0; i < 4; i++) {
      catalog.addToCart(nasi);
      catalog.addToCart(jeruk);
    }
    expect(catalog.cartItemCount, 8);

    // Stock was sold elsewhere while the cart was open.
    nasiStock = 2;
    jerukStock = 0;
    await catalog.loadMenuItems();

    expect(catalog.cart.length, 1);
    expect(catalog.cart.first.menuItem.name, 'Nasi Goreng');
    expect(catalog.cart.first.quantity, 2);
    // The line must follow the fresh stock, or increase would cap too high.
    expect(catalog.cart.first.menuItem.stock, 2);
    expect(catalog.cartTotal, 20000);
  });

  test('checkout posts the cart and returns the pending transaction',
      () async {
    String? sentBody;
    final catalog = _viewModel((request) async {
      sentBody = request.body;
      return http.Response(_pendingTransaction, 201, headers: _jsonHeaders);
    });
    catalog.addToCart(_nasiGoreng);
    catalog.addToCart(_nasiGoreng);

    final transaction = await catalog.checkout();

    expect(jsonDecode(sentBody!), {
      'items': [
        {'menu_item_id': 1, 'quantity': 2}
      ]
    });
    expect(transaction, isNotNull);
    expect(transaction!.isPending, true);
    // The payment screen may still be cancelled, so the cart stays.
    expect(catalog.cart.length, 1);
    expect(catalog.isSubmitting, false);
  });

  test('checkout refuses a second call while the first is in flight',
      () async {
    final gate = Completer<http.Response>();
    var hits = 0;
    final catalog = _viewModel((request) {
      hits++;
      return gate.future;
    });
    catalog.addToCart(_nasiGoreng);

    final first = catalog.checkout();
    final second = await catalog.checkout();
    // The mock is only reached after a few microtask turns, so yield once;
    // otherwise hits would still read 0 and the test passes for the wrong reason.
    // Let the first request travel through the http client to the mock.
    await Future<void>.delayed(Duration.zero);

    expect(second, isNull);
    expect(hits, 1);
    expect(catalog.isSubmitting, true);

    gate.complete(
        http.Response(_pendingTransaction, 201, headers: _jsonHeaders));
    expect(await first, isNotNull);
    expect(hits, 1);
    expect(catalog.isSubmitting, false);
  });

  test('checkout on an empty cart does not call the server', () async {
    var hits = 0;
    final catalog = _viewModel((request) async {
      hits++;
      return http.Response('', 500);
    });

    final transaction = await catalog.checkout();

    expect(transaction, isNull);
    expect(hits, 0);
    expect(catalog.errorMessage, isNotNull);
  });

  test(
      'a server error during checkout leaves the cart intact and sets errorMessage',
      () async {
    final catalog = _viewModel((request) async {
      return http.Response('{"message":"Stok Nasi Goreng tidak cukup."}', 409,
          headers: _jsonHeaders);
    });
    catalog.addToCart(_nasiGoreng);

    final transaction = await catalog.checkout();

    expect(transaction, isNull);
    expect(catalog.cart.length, 1);
    expect(catalog.errorMessage, 'Stok Nasi Goreng tidak cukup.');
    expect(catalog.isSubmitting, false);
  });

  test('finishSale empties the cart and reloads the catalogue', () async {
    var menuHits = 0;
    final catalog = _viewModel((request) async {
      menuHits++;
      return http.Response(
          _menuJson([_row(1, 'Nasi Goreng', 'food', 10000, 13)]), 200,
          headers: _jsonHeaders);
    });
    catalog.addToCart(_nasiGoreng);

    await catalog.finishSale();

    expect(catalog.cart, isEmpty);
    expect(menuHits, 1);
    expect(catalog.foods.first.stock, 13);
  });

  test(
      'a failed catalogue load sets a readable message, and a later success clears it',
      () async {
    var serverIsDown = true;
    final catalog = _viewModel((request) async {
      if (serverIsDown) throw http.ClientException('connection refused');
      return http.Response(
          _menuJson([_row(1, 'Nasi Goreng', 'food', 10000, 15)]), 200,
          headers: _jsonHeaders);
    });

    await catalog.loadMenuItems();

    expect(catalog.foods, isEmpty);
    expect(catalog.drinks, isEmpty);
    expect(catalog.isLoading, false);
    expect(catalog.errorMessage, contains('config.dart'));

    serverIsDown = false;
    await catalog.loadMenuItems();

    expect(catalog.errorMessage, isNull);
    expect(catalog.foods.length, 1);
  });
}
