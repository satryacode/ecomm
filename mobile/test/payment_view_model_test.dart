import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/models/transaction.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/viewmodels/payment_view_model.dart';

const _jsonHeaders = {'content-type': 'application/json'};

const _items =
    '[{"menu_item_id":1,"name":"Mie Ayam","quantity":2,'
    '"price":10000,"subtotal":20000}]';

const _paidBody =
    '{"data":{"id":8,"status":"paid","total":20000,'
    '"paid_at":"2026-11-14T10:30:00+07:00","items":$_items}}';

const _failedBody =
    '{"data":{"id":8,"status":"failed","total":20000,"paid_at":null,'
    '"items":$_items}}';

// The exact wording TransactionController::complete builds with Arr::join.
const _stockSentence =
    'Stok tidak cukup untuk Mie Ayam. Pembayaran belum bisa diselesaikan.';

const _conflictBody =
    '{"message":"$_stockSentence","items":'
    '[{"menu_item_id":1,"name":"Mie Ayam","requested":2,"available":1}]}';

const _pending = Transaction(
  id: 8,
  status: 'pending',
  total: 20000,
  paidAt: null,
  items: [],
);

PaymentViewModel _viewModel(
    Future<http.Response> Function(http.Request) handler) {
  return PaymentViewModel(ApiService(client: MockClient(handler)), _pending);
}

void main() {
  test('complete turns the sale into a paid transaction', () async {
    final payment = _viewModel((request) async {
      expect(request.url.path, endsWith('/transactions/8/complete'));
      return http.Response(_paidBody, 200, headers: _jsonHeaders);
    });

    final result = await payment.complete();

    expect(result, isTrue);
    expect(payment.transaction.isPending, isFalse);
    expect(payment.transaction.paidAt, isNotNull);
    expect(payment.errorMessage, isNull);
  });

  test('a 409 for short stock keeps the sale pending and shows the server sentence',
      () async {
    final payment = _viewModel((request) async {
      return http.Response(_conflictBody, 409, headers: _jsonHeaders);
    });

    final result = await payment.complete();

    expect(result, isFalse);
    expect(payment.transaction.isPending, isTrue);
    expect(payment.errorMessage, _stockSentence);
  });

  test('cancel turns the sale into a failed transaction', () async {
    final payment = _viewModel((request) async {
      expect(request.url.path, endsWith('/transactions/8/cancel'));
      return http.Response(_failedBody, 200, headers: _jsonHeaders);
    });

    final result = await payment.cancel();

    expect(result, isTrue);
    expect(payment.transaction.status, 'failed');
  });

  test('cancel still works after a failed complete', () async {
    final payment = _viewModel((request) async {
      if (request.url.path.endsWith('/complete')) {
        return http.Response(_conflictBody, 409, headers: _jsonHeaders);
      }
      return http.Response(_failedBody, 200, headers: _jsonHeaders);
    });

    expect(await payment.complete(), isFalse);
    expect(await payment.cancel(), isTrue);
    expect(payment.transaction.status, 'failed');
  });

  test('complete refuses a second call while the first is in flight', () async {
    final gate = Completer<http.Response>();
    var calls = 0;
    final payment = _viewModel((request) {
      calls++;
      return gate.future;
    });

    final first = payment.complete();
    final second = payment.complete();

    expect(payment.isSubmitting, isTrue);
    expect(await second, isFalse);

    gate.complete(http.Response(_paidBody, 200, headers: _jsonHeaders));
    expect(await first, isTrue);
    expect(calls, 1);
    expect(payment.isSubmitting, isFalse);
  });

  test('cancel is refused while a complete is in flight, and the reverse',
      () async {
    final gate = Completer<http.Response>();
    var calls = 0;
    final payment = _viewModel((request) {
      calls++;
      return gate.future;
    });

    final complete = payment.complete();
    // Assert the hit count only after the gate opens: the mock is reached after async turns.
    expect(await payment.cancel(), isFalse);

    gate.complete(http.Response(_paidBody, 200, headers: _jsonHeaders));
    await complete;
    expect(calls, 1);

    // Now the reverse, on a fresh view model.
    final gate2 = Completer<http.Response>();
    var calls2 = 0;
    final other = _viewModel((request) {
      calls2++;
      return gate2.future;
    });

    final cancel = other.cancel();
    expect(await other.complete(), isFalse);

    gate2.complete(http.Response(_failedBody, 200, headers: _jsonHeaders));
    await cancel;
    expect(calls2, 1);
  });

  test('an unreachable server during complete leaves the sale pending with a readable message',
      () async {
    final payment = _viewModel((request) async {
      throw http.ClientException('connection refused');
    });

    final result = await payment.complete();

    expect(result, isFalse);
    expect(payment.transaction.isPending, isTrue);
    expect(payment.errorMessage, isNotNull);
    expect(payment.errorMessage, isNotEmpty);
    expect(payment.isSubmitting, isFalse);
  });

  test('a connection failure is not reported as a stock conflict', () async {
    final offline = _viewModel((request) async {
      throw http.ClientException('connection refused');
    });

    expect(await offline.complete(), isFalse);
    expect(offline.errorMessage, contains('config.dart'));
    expect(offline.errorStatusCode, isNull);

    final conflict = _viewModel((request) async {
      return http.Response(_conflictBody, 409, headers: _jsonHeaders);
    });

    expect(await conflict.complete(), isFalse);
    expect(conflict.errorStatusCode, 409);
  });

  test('a second attempt clears the previous failure on the same screen',
      () async {
    var answerWithConflict = true;
    final payment = _viewModel((request) async {
      if (answerWithConflict) {
        return http.Response(_conflictBody, 409, headers: _jsonHeaders);
      }
      throw http.ClientException('connection refused');
    });

    expect(await payment.complete(), isFalse);
    expect(payment.errorStatusCode, 409);

    answerWithConflict = false;
    expect(await payment.complete(), isFalse);
    expect(payment.errorStatusCode, isNull);
    expect(payment.errorMessage, contains('config.dart'));
  });
}
