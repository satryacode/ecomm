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
  bool _errorIsStockConflict = false;

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  /// True only for a 409: the server says stock is short, so our numbers are stale.
  bool get errorIsStockConflict => _errorIsStockConflict;

  /// The customer has paid. True when the sale is now paid; false when the
  /// server refused (for example 409, stock too low) and it is still pending.
  Future<bool> complete() => _submit(() => _api.completeTransaction(transaction.id));

  /// The sale is abandoned. True when the sale is now failed.
  Future<bool> cancel() => _submit(() => _api.cancelTransaction(transaction.id));

  void clearError() {
    _errorMessage = null;
    _errorIsStockConflict = false;
    notifyListeners();
  }

  Future<bool> _submit(Future<Transaction> Function() call) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    _errorIsStockConflict = false;
    notifyListeners();

    try {
      transaction = await call();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _errorIsStockConflict = e.statusCode == 409;
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
