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

/// For the countdown tests where nothing may reach the server.
Future<http.Response> _neverCalled(http.Request request) async {
  fail('unexpected request: ${request.url}');
}

/// A periodic timer fired by hand. The fake clock of testWidgets delivers every
/// tick one by one; a real timer that was held back fires once, with [tick]
/// moved on by every period that passed.
class _HeldBackTimer implements Timer {
  _HeldBackTimer(this._callback);

  final void Function(Timer) _callback;
  int _tick = 0;
  bool _isActive = true;

  /// Fires once, [seconds] periods after the last time.
  void fireAfter(int seconds) {
    if (!_isActive) return;
    _tick += seconds;
    _callback(this);
  }

  @override
  int get tick => _tick;

  @override
  bool get isActive => _isActive;

  @override
  void cancel() => _isActive = false;
}

/// Starts the countdown of [payment] on a timer the test fires itself.
_HeldBackTimer _startHeldBack(
  PaymentViewModel payment, {
  required void Function() onExpired,
}) {
  late _HeldBackTimer timer;
  runZoned(
    () => payment.startCountdown(onExpired: onExpired),
    zoneSpecification: ZoneSpecification(
      createPeriodicTimer: (self, parent, zone, period, callback) =>
          timer = _HeldBackTimer(callback),
    ),
  );
  return timer;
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

  // The countdown tests use testWidgets for its fake clock: tester.pump(d) is
  // what moves time, and a timer still pending at the end fails the test.

  testWidgets('the countdown starts at 60 and drops by one each second',
      (tester) async {
    final payment = _viewModel(_neverCalled);
    var notifications = 0;
    payment.addListener(() => notifications++);

    expect(PaymentViewModel.countdownSeconds, 60);
    expect(payment.secondsLeft, 60);
    expect(payment.isRunning, isFalse);
    expect(payment.isExpired, isFalse);

    payment.startCountdown(onExpired: () {});

    expect(payment.secondsLeft, 60);
    expect(payment.isRunning, isTrue);

    await tester.pump(const Duration(seconds: 1));
    expect(payment.secondsLeft, 59);
    expect(notifications, 1);

    await tester.pump(const Duration(seconds: 1));
    expect(payment.secondsLeft, 58);
    expect(notifications, 2);

    payment.dispose();
  });

  testWidgets('onExpired fires exactly once, when the clock reaches zero',
      (tester) async {
    final payment = _viewModel(_neverCalled);
    var expiries = 0;
    payment.startCountdown(onExpired: () {
      expiries++;
      // The state is already final by the time the screen is told. expectSync,
      // because this runs from the timer while pump() is still in progress.
      expectSync(payment.isExpired, isTrue);
      expectSync(payment.isRunning, isFalse);
    });

    await tester.pump(const Duration(seconds: 59));
    expect(expiries, 0);
    expect(payment.secondsLeft, 1);
    expect(payment.isExpired, isFalse);

    await tester.pump(const Duration(seconds: 1));
    expect(expiries, 1);
    expect(payment.secondsLeft, 0);
    expect(payment.isExpired, isTrue);
    expect(payment.isRunning, isFalse);

    await tester.pump(const Duration(seconds: 120));
    expect(expiries, 1);
    expect(payment.secondsLeft, 0);

    payment.dispose();
  });

  testWidgets('complete stops the clock for good', (tester) async {
    final payment = _viewModel((request) async {
      return http.Response(_paidBody, 200, headers: _jsonHeaders);
    });
    var expiries = 0;
    payment.startCountdown(onExpired: () => expiries++);
    await tester.pump(const Duration(seconds: 10));

    final result = payment.complete();
    await tester.pump();
    expect(await result, isTrue);

    expect(payment.isRunning, isFalse);
    await tester.pump(const Duration(seconds: 120));
    expect(expiries, 0);
    expect(payment.secondsLeft, 50);
    expect(payment.isExpired, isFalse);

    payment.dispose();
  });

  testWidgets('cancel stops the clock for good', (tester) async {
    final payment = _viewModel((request) async {
      return http.Response(_failedBody, 200, headers: _jsonHeaders);
    });
    var expiries = 0;
    payment.startCountdown(onExpired: () => expiries++);
    await tester.pump(const Duration(seconds: 10));

    final result = payment.cancel();
    await tester.pump();
    expect(await result, isTrue);

    expect(payment.isRunning, isFalse);
    await tester.pump(const Duration(seconds: 120));
    expect(expiries, 0);
    expect(payment.secondsLeft, 50);
    expect(payment.isExpired, isFalse);

    payment.dispose();
  });

  testWidgets('the clock is stopped before the server answers', (tester) async {
    final gate = Completer<http.Response>();
    final payment = _viewModel((request) => gate.future);
    payment.startCountdown(onExpired: () {});
    await tester.pump(const Duration(seconds: 10));

    final result = payment.complete();

    expect(payment.isSubmitting, isTrue);
    expect(payment.isRunning, isFalse);

    gate.complete(http.Response(_paidBody, 200, headers: _jsonHeaders));
    await tester.pump();
    expect(await result, isTrue);

    payment.dispose();
  });

  testWidgets('a refused complete leaves the clock dead', (tester) async {
    final payment = _viewModel((request) async {
      return http.Response(_conflictBody, 409, headers: _jsonHeaders);
    });
    var expiries = 0;
    payment.startCountdown(onExpired: () => expiries++);
    await tester.pump(const Duration(seconds: 10));

    final result = payment.complete();
    await tester.pump();
    expect(await result, isFalse);
    expect(payment.transaction.isPending, isTrue);

    expect(payment.isRunning, isFalse);
    // The clock never runs again on this screen, even if asked to.
    payment.startCountdown(onExpired: () => expiries++);
    expect(payment.isRunning, isFalse);

    await tester.pump(const Duration(seconds: 120));
    expect(expiries, 0);
    expect(payment.secondsLeft, 50);
    expect(payment.isExpired, isFalse);

    payment.dispose();
  });

  testWidgets('dispose before expiry leaves no timer behind', (tester) async {
    final payment = _viewModel(_neverCalled);
    var expiries = 0;
    payment.startCountdown(onExpired: () => expiries++);
    await tester.pump(const Duration(seconds: 10));

    payment.dispose();

    expect(payment.isRunning, isFalse);
    await tester.pump(const Duration(seconds: 120));
    expect(expiries, 0);
    expect(payment.secondsLeft, 50);
  });

  testWidgets('a second startCountdown while running is ignored',
      (tester) async {
    final payment = _viewModel(_neverCalled);
    var first = 0;
    var second = 0;
    payment.startCountdown(onExpired: () => first++);
    payment.startCountdown(onExpired: () => second++);

    await tester.pump(const Duration(seconds: 1));
    expect(payment.secondsLeft, 59);

    await tester.pump(const Duration(seconds: 59));
    expect(first, 1);
    expect(second, 0);

    payment.dispose();
  });

  test('a timer that was held back counts every second it missed', () {
    final payment = _viewModel(_neverCalled);
    final timer = _startHeldBack(payment, onExpired: () {});

    timer.fireAfter(1);
    expect(payment.secondsLeft, 59);

    timer.fireAfter(45);
    expect(payment.secondsLeft, 14);
    expect(payment.isExpired, isFalse);

    payment.dispose();
  });

  test('a stall past the deadline expires the QR at the next firing, once', () {
    final payment = _viewModel(_neverCalled);
    var expiries = 0;
    final timer = _startHeldBack(payment, onExpired: () => expiries++);
    timer.fireAfter(10);

    timer.fireAfter(75);

    expect(payment.secondsLeft, 0);
    expect(payment.isExpired, isTrue);
    expect(payment.isRunning, isFalse);
    expect(timer.isActive, isFalse);
    expect(expiries, 1);

    timer.fireAfter(1);
    expect(expiries, 1);

    payment.dispose();
  });
}
