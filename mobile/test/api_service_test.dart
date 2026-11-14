import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/models/cart_line.dart';
import 'package:kantin_pos/models/menu_item.dart';
import 'package:kantin_pos/services/api_exception.dart';
import 'package:kantin_pos/services/api_service.dart';

const _jsonHeaders = {'content-type': 'application/json'};

// A pending sale in the shape the server sends it.
const _transactionJson =
    '{"id":8,"status":"pending","total":20000,"paid_at":null,'
    '"items":[{"menu_item_id":1,"name":"Nasi Goreng","quantity":2,'
    '"price":10000,"subtotal":20000}]}';

/// Runs [call] and returns the ApiException it throws.
Future<ApiException> _catchApiException(Future<void> Function() call) async {
  try {
    await call();
  } on ApiException catch (e) {
    return e;
  }
  fail('expected an ApiException, but nothing was thrown');
}

void main() {
  test('login posts the credentials and keeps the token', () async {
    late http.Request seen;
    final service = ApiService(client: MockClient((request) async {
      seen = request;
      return http.Response(
        '{"token":"1|abcdef","user":{"id":1,"name":"Kasir Kantin","username":"kasir"}}',
        200,
        headers: _jsonHeaders,
      );
    }));

    final name = await service.login(username: 'kasir', password: 'kasir123');

    expect(seen.url.toString(), 'http://localhost:8000/api/login');
    expect(jsonDecode(seen.body), {'username': 'kasir', 'password': 'kasir123'});
    expect(name, 'Kasir Kantin');
    expect(service.token, '1|abcdef');
  });

  test('every later request carries the bearer token', () async {
    late http.Request seen;
    final service = ApiService(client: MockClient((request) async {
      seen = request;
      return http.Response('{"data":[]}', 200, headers: _jsonHeaders);
    }));
    service.token = '1|abcdef';

    await service.fetchMenuItems();

    expect(seen.headers['Authorization'], 'Bearer 1|abcdef');
  });

  test('a 422 shows the field error, not the aggregated message', () async {
    final service = ApiService(client: MockClient((request) async {
      return http.Response(
        '{"message":"Username atau password salah. (and 1 more error)",'
        '"errors":{"username":["Username atau password salah."]}}',
        422,
        headers: _jsonHeaders,
      );
    }));

    final error = await _catchApiException(
        () => service.login(username: 'kasir', password: 'salah'));

    expect(error.message, 'Username atau password salah.');
  });

  test('a 422 with several field errors shows all of them', () async {
    final service = ApiService(client: MockClient((request) async {
      return http.Response(
        '{"message":"...","errors":{"items":['
        '"Stok Mie Ayam tidak cukup: diminta 3, sisa 2.",'
        '"Stok Es Jeruk tidak cukup: diminta 5, sisa 1."]}}',
        422,
        headers: _jsonHeaders,
      );
    }));
    service.token = '1|abcdef';

    final error = await _catchApiException(() => service.createTransaction([]));

    expect(error.message, contains('Stok Mie Ayam tidak cukup: diminta 3, sisa 2.'));
    expect(error.message, contains('Stok Es Jeruk tidak cukup: diminta 5, sisa 1.'));
  });

  test('a 409 on complete surfaces the server sentence and the status code', () async {
    final service = ApiService(client: MockClient((request) async {
      return http.Response(
        '{"message":"Stok Mie Ayam tidak cukup. Pembayaran belum bisa diselesaikan.",'
        '"items":[{"name":"Mie Ayam","requested":3,"available":2}]}',
        409,
        headers: _jsonHeaders,
      );
    }));
    service.token = '1|abcdef';

    final error = await _catchApiException(() => service.completeTransaction(8));

    expect(error.message,
        'Stok Mie Ayam tidak cukup. Pembayaran belum bisa diselesaikan.');
    expect(error.statusCode, 409);
  });

  test('an unreachable server becomes a sentence naming lib/config.dart', () async {
    final service = ApiService(client: MockClient((request) async {
      throw http.ClientException('Connection refused');
    }));

    final error = await _catchApiException(() => service.fetchMenuItems());

    expect(error.message, contains('config.dart'));
    expect(error.message, isNot(contains('ClientException')));
    expect(error.statusCode, isNull);
  });

  test('a 401 says the session ended', () async {
    final service = ApiService(client: MockClient((request) async {
      return http.Response('{"message":"Unauthenticated."}', 401,
          headers: _jsonHeaders);
    }));
    service.token = 'basi';

    final error = await _catchApiException(() => service.fetchMenuItems());

    expect(error.message, isNot('Unauthenticated.'));
    expect(error.message, contains('login'));
    expect(error.statusCode, 401);
  });

  test('createTransaction sends only menu_item_id and quantity', () async {
    late http.Request seen;
    final service = ApiService(client: MockClient((request) async {
      seen = request;
      return http.Response('{"data":$_transactionJson}', 201,
          headers: _jsonHeaders);
    }));
    service.token = '1|abcdef';
    const noodle = MenuItem(
        id: 1, name: 'Nasi Goreng', category: 'food', price: 10000, stock: 15);

    final transaction =
        await service.createTransaction([CartLine(menuItem: noodle, quantity: 2)]);

    expect(jsonDecode(seen.body), {
      'items': [
        {'menu_item_id': 1, 'quantity': 2}
      ]
    });
    expect(transaction.id, 8);
    expect(transaction.isPending, isTrue);
    expect(transaction.items.single.name, 'Nasi Goreng');
  });

  test('logout clears the token even though the server sends no body', () async {
    final service = ApiService(client: MockClient((request) async {
      return http.Response('', 204);
    }));
    service.token = '1|abcdef';

    await service.logout();

    expect(service.token, isNull);
  });

  test('fetchHistory puts the date in the query string', () async {
    late http.Request seen;
    final service = ApiService(client: MockClient((request) async {
      seen = request;
      return http.Response(
        '{"data":{"date":"2026-11-14","total_income":0,"transaction_count":0,"transactions":[]}}',
        200,
        headers: _jsonHeaders,
      );
    }));
    service.token = '1|abcdef';

    final summary = await service.fetchHistory('2026-11-14');

    expect(seen.url.queryParameters['date'], '2026-11-14');
    expect(summary.date, '2026-11-14');
  });
}
