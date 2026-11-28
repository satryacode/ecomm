import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/format.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/viewmodels/history_view_model.dart';

const _jsonHeaders = {'content-type': 'application/json'};

const _items =
    '[{"menu_item_id":1,"name":"Mie Ayam","quantity":2,'
    '"price":10000,"subtotal":20000}]';

const _day =
    '{"data":{"date":"2026-11-14","total_income":92000,'
    '"transaction_count":2,"transactions":['
    '{"id":37,"status":"paid","total":72000,'
    '"paid_at":"2026-11-14T13:42:00+07:00","items":$_items},'
    '{"id":36,"status":"paid","total":20000,'
    '"paid_at":"2026-11-14T10:30:00+07:00","items":$_items}]}}';

const _emptyDay =
    '{"data":{"date":"2026-11-20","total_income":0,'
    '"transaction_count":0,"transactions":[]}}';

HistoryViewModel _viewModel(
    Future<http.Response> Function(http.Request) handler) {
  return HistoryViewModel(ApiService(client: MockClient(handler)));
}

void main() {
  test('load asks for today and keeps the summary', () async {
    late String askedDate;
    final history = _viewModel((request) async {
      expect(request.url.path, endsWith('/transactions'));
      askedDate = request.url.queryParameters['date']!;
      return http.Response(_day, 200, headers: _jsonHeaders);
    });

    await history.load();

    expect(askedDate, formatDateParam(DateTime.now()));
    expect(history.summary!.totalIncome, 92000);
    expect(history.errorMessage, isNull);
    expect(history.isLoading, isFalse);
  });

  test('a day with no sales is zeros and an empty list, not an error',
      () async {
    final history = _viewModel((request) async {
      return http.Response(_emptyDay, 200, headers: _jsonHeaders);
    });

    await history.load();

    expect(history.errorMessage, isNull);
    expect(history.summary!.transactionCount, 0);
    expect(history.summary!.transactions, isEmpty);
  });

  test('previousDay and nextDay move one day and refetch', () async {
    final asked = <String>[];
    final history = _viewModel((request) async {
      asked.add(request.url.queryParameters['date']!);
      return http.Response(_emptyDay, 200, headers: _jsonHeaders);
    });

    await history.load();
    await history.previousDay();

    final first = DateTime.parse(asked[0]);
    expect(asked.length, 2);
    expect(asked[1],
        formatDateParam(DateTime(first.year, first.month, first.day - 1)));
    expect(history.dateParam, asked[1]);

    await history.nextDay();

    expect(asked.length, 3);
    expect(asked[2], asked[0]);
    expect(history.dateParam, asked[0]);
  });

  test('a future date is allowed and simply comes back empty', () async {
    final asked = <String>[];
    final history = _viewModel((request) async {
      asked.add(request.url.queryParameters['date']!);
      return http.Response(_emptyDay, 200, headers: _jsonHeaders);
    });

    await history.nextDay();

    final now = DateTime.now();
    expect(asked.single, formatDateParam(DateTime(now.year, now.month, now.day + 1)));
    expect(history.errorMessage, isNull);
    expect(history.summary!.transactions, isEmpty);
  });

  test('an unreachable server sets a readable message and keeps the old summary',
      () async {
    var calls = 0;
    final history = _viewModel((request) async {
      calls++;
      if (calls == 1) return http.Response(_day, 200, headers: _jsonHeaders);
      throw http.ClientException('no route to host');
    });

    await history.load();
    await history.previousDay();

    expect(history.errorMessage, contains('Tidak bisa terhubung'));
    expect(history.summary!.totalIncome, 92000);
    expect(history.isLoading, isFalse);
  });

  test('a response that arrives after the date moved on is discarded',
      () async {
    final held = Completer<http.Response>();
    var calls = 0;
    final history = _viewModel((request) {
      calls++;
      if (calls == 1) return held.future; // today: answered late
      return Future.value(http.Response(_emptyDay, 200, headers: _jsonHeaders));
    });

    final today = history.dateParam;
    final firstLoad = history.load(); // deliberately not awaited
    await history.previousDay();
    final yesterday = history.dateParam;

    held.complete(http.Response(_day, 200, headers: _jsonHeaders));
    await firstLoad;

    expect(yesterday, isNot(today));
    expect(history.dateParam, yesterday);
    expect(history.summary!.totalIncome, 0);
    expect(history.isLoading, isFalse);
  });

  test('a failure that arrives after the date moved on is discarded too',
      () async {
    final held = Completer<http.Response>();
    var calls = 0;
    final history = _viewModel((request) {
      calls++;
      if (calls == 1) return held.future; // today: fails late
      return Future.value(http.Response(_emptyDay, 200, headers: _jsonHeaders));
    });

    final firstLoad = history.load(); // deliberately not awaited
    await history.previousDay();

    held.completeError(http.ClientException('no route to host'));
    await firstLoad;

    expect(history.errorMessage, isNull);
    expect(history.summary!.transactionCount, 0);
    expect(history.isLoading, isFalse);
  });

  test('a response that arrives after the screen closed raises nothing',
      () async {
    final held = Completer<http.Response>();
    final history = _viewModel((request) => held.future);

    // HomeView creates this view model when Riwayat is opened and disposes it
    // when the cashier leaves. Opening Riwayat on a dead server and going back
    // to Katalog before the 10s timeout is exactly this sequence: the request
    // is still in flight when dispose() runs.
    final pending = history.load(); // deliberately not awaited
    history.dispose();
    held.complete(http.Response(_day, 200, headers: _jsonHeaders));

    // notifyListeners() on a disposed ChangeNotifier throws a FlutterError in
    // debug, which is how every student runs this project.
    await expectLater(pending, completes);
  });

  test('select keeps the sale and tells the listeners', () async {
    final history = _viewModel((request) async {
      return http.Response(_day, 200, headers: _jsonHeaders);
    });
    await history.load();
    expect(history.selected, isNull);
    var notified = 0;
    history.addListener(() => notified++);

    history.select(history.summary!.transactions.last);

    expect(history.selected!.id, 36);
    expect(notified, 1);
  });

  for (final forward in [false, true]) {
    final move = forward ? 'nextDay' : 'previousDay';
    test('$move clears the selected sale at once', () async {
      final held = Completer<http.Response>();
      var calls = 0;
      final history = _viewModel((request) {
        if (++calls > 1) return held.future;
        return Future.value(http.Response(_day, 200, headers: _jsonHeaders));
      });
      await history.load();
      history.select(history.summary!.transactions.first);

      // Not awaited: it must be gone before the server has answered.
      final pending = forward ? history.nextDay() : history.previousDay();

      expect(history.selected, isNull);
      held.complete(http.Response(_emptyDay, 200, headers: _jsonHeaders));
      await pending;
      expect(history.selected, isNull);
    });
  }

  test('a sale from the day being left cannot be selected while the next loads',
      () async {
    final held = Completer<http.Response>();
    var calls = 0;
    final history = _viewModel((request) {
      if (++calls > 1) return held.future;
      return Future.value(http.Response(_day, 200, headers: _jsonHeaders));
    });
    await history.load();

    // The old day's list stays on screen until the new one arrives.
    final pending = history.previousDay();
    history.select(history.summary!.transactions.first);

    expect(history.selected, isNull);
    held.complete(http.Response(_emptyDay, 200, headers: _jsonHeaders));
    await pending;
    expect(history.selected, isNull);
  });
}
