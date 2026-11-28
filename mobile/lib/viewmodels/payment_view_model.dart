import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/transaction.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';

/// State behind the payment screen: one pending sale, finished one of two ways.
class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(this._api, this.transaction);

  /// How long the cashier has to act before the QR expires.
  static const int countdownSeconds = 60;

  final ApiService _api;

  /// Replaced by the server's answer when a call succeeds.
  Transaction transaction;

  // One flag for both buttons: they sit side by side, so while either call
  // is in flight the other must be refused too.
  bool _isSubmitting = false;
  String? _errorMessage;
  int? _errorStatusCode; // the server's status, null when it never answered

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  /// The server's HTTP status for the last failure, or null if it never answered.
  int? get errorStatusCode => _errorStatusCode;

  Timer? _timer; // non-null only while the clock is running
  bool _countdownStopped = false;
  int _secondsLeft = countdownSeconds;

  int get secondsLeft => _secondsLeft;
  bool get isExpired => _secondsLeft == 0;
  bool get isRunning => _timer != null;

  /// Starts the clock, calling [onExpired] once if it reaches zero. Ignored
  /// while the clock is running, and after it has been stopped.
  void startCountdown({required VoidCallback onExpired}) {
    if (isRunning || _countdownStopped) return;

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      // Not one second per call: a timer that was held back is called once for
      // all the periods it missed, and tick counts every one of them.
      _secondsLeft = max(0, countdownSeconds - timer.tick);
      if (isExpired) stopCountdown();
      notifyListeners();
      if (isExpired) onExpired();
    });
  }

  /// Stops the clock for good: it never restarts. Does not notify listeners,
  /// because [dispose] calls it too.
  void stopCountdown() {
    _countdownStopped = true;
    _timer?.cancel();
    _timer = null;
  }

  /// The customer has paid. True when the sale is now paid; false when the
  /// server refused (for example 409) and it is still pending.
  Future<bool> complete() => _submit(() => _api.completeTransaction(transaction.id));

  /// The sale is abandoned. True when the sale is now failed.
  Future<bool> cancel() => _submit(() => _api.cancelTransaction(transaction.id));

  Future<bool> _submit(Future<Transaction> Function() call) async {
    if (_isSubmitting) return false;
    // Before the await: once the cashier has acted, the clock must not expire
    // a sale whose request is still on its way.
    stopCountdown();
    _isSubmitting = true;
    _errorMessage = null;
    _errorStatusCode = null;
    notifyListeners();

    try {
      transaction = await call();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _errorStatusCode = e.statusCode;
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    stopCountdown();
    super.dispose();
  }
}
