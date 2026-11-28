import 'package:flutter/foundation.dart';

import '../format.dart';
import '../models/daily_summary.dart';
import '../models/transaction.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';

/// State behind the history screen: one date at a time.
class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel(this._api) : _selectedDate = _today();

  final ApiService _api;

  DateTime _selectedDate;

  // HomeView disposes this view model when the cashier leaves Riwayat, while
  // load() may still be waiting on the server. notifyListeners() on a disposed
  // ChangeNotifier throws in debug, so the notifies in load() are guarded. The
  // view models in main.dart need no such flag: they sit above MaterialApp and
  // are never disposed while the app runs.
  bool _disposed = false;

  bool _isLoading = false;
  String? _errorMessage;
  DailySummary? _summary;
  Transaction? _selected;

  /// Always a date with no time, so adding or subtracting days cannot drift.
  DateTime get selectedDate => _selectedDate;
  String get dateParam => formatDateParam(_selectedDate);
  String get dateLabel => formatDateIndonesian(_selectedDate);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// The last day that loaded. A failed load leaves it untouched.
  DailySummary? get summary => _summary;

  /// The sale whose rows are on show, or null.
  Transaction? get selected => _selected;

  /// Ignored while a day is loading: the list still on screen then belongs to
  /// the day being left, not to the date above it.
  void select(Transaction t) {
    if (_isLoading) return;
    _selected = t;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    final requestedDate = dateParam;
    _isLoading = true;
    _errorMessage = null;
    if (!_disposed) notifyListeners();

    try {
      final result = await _api.fetchHistory(requestedDate);
      // The cashier may have pressed an arrow while this request was in
      // flight. An answer for a date no longer on screen must not replace
      // the one that is.
      if (requestedDate != dateParam) return;
      _summary = result;
    } on ApiException catch (e) {
      if (requestedDate != dateParam) return;
      _errorMessage = e.message;
    } finally {
      // Only the request for the date on screen may end the loading state.
      if (requestedDate == dateParam) {
        _isLoading = false;
        if (!_disposed) notifyListeners();
      }
    }
  }

  Future<void> previousDay() => _moveBy(-1);

  /// Not limited to today: the server answers a future day with an empty list.
  Future<void> nextDay() => _moveBy(1);

  Future<void> _moveBy(int days) {
    // DateTime(y, m, d) rolls over month ends by itself, and unlike adding a
    // Duration it is not thrown off by a daylight-saving hour.
    _selectedDate = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day + days,
    );
    // A sale belongs to its day. load() tells the listeners.
    _selected = null;
    return load();
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
}
