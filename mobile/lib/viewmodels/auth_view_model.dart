import 'package:flutter/foundation.dart';

import '../services/api_exception.dart';
import '../services/api_service.dart';

/// State behind the login screen: who is logged in, and what went wrong.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._api);

  final ApiService _api;

  bool _isLoading = false;
  String? _errorMessage;
  String? _cashierName;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Null when logged out.
  String? get cashierName => _cashierName;
  bool get isLoggedIn => _cashierName != null;

  Future<void> login(String username, String password) async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _cashierName = await _api.login(username: username, password: password);
    } on ApiException catch (e) {
      // The message is already a sentence a cashier can read.
      _errorMessage = e.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();

    try {
      await _api.logout();
    } on ApiException {
      // If the server cannot be reached the session still ends locally.
    } finally {
      _cashierName = null;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Ends the session without asking the server, for when the server has
  /// already said the token is dead (HTTP 401). There is nothing left to
  /// revoke, so unlike [logout] this sends no request and cannot fail.
  /// main.dart shows the login screen again as soon as [isLoggedIn] flips.
  void endSession() {
    _api.token = null;
    _cashierName = null;
    _errorMessage = null;
    notifyListeners();
  }
}
