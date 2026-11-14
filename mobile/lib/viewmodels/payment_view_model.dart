import 'package:flutter/foundation.dart';

import '../models/transaction.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';

/// State behind the payment screen: one pending sale, finished one of two ways.
class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(this._api, this.transaction);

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

  /// The customer has paid. True when the sale is now paid; false when the
  /// server refused (for example 409) and it is still pending.
  Future<bool> complete() => _submit(() => _api.completeTransaction(transaction.id));

  /// The sale is abandoned. True when the sale is now failed.
  Future<bool> cancel() => _submit(() => _api.cancelTransaction(transaction.id));

  Future<bool> _submit(Future<Transaction> Function() call) async {
    if (_isSubmitting) return false;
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
}
