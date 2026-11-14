import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/cart_line.dart';
import '../models/daily_summary.dart';
import '../models/menu_item.dart';
import '../models/transaction.dart';
import 'api_exception.dart';

/// The one place where the app talks HTTP to the Laravel backend.
///
/// Each public method is one endpoint. The private helpers at the bottom
/// send the request and turn every failure into an [ApiException].
class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// The Sanctum token. Set by [login], cleared by [logout].
  /// It lives only in memory, so a page reload means logging in again.
  String? token;

  /// POST /login. The body is NOT wrapped in "data".
  /// Returns the cashier's name.
  Future<String> login({
    required String username,
    required String password,
  }) async {
    final body = await _post('/login', {
      'username': username,
      'password': password,
    });
    token = body['token'] as String;
    return body['user']['name'] as String;
  }

  /// POST /logout. The server answers 204 with no body.
  Future<void> logout() async {
    try {
      await _post('/logout');
    } finally {
      // Even if the server could not be reached, the local session ends.
      token = null;
    }
  }

  /// GET /menu-items. The list is under "data".
  Future<List<MenuItem>> fetchMenuItems() async {
    final body = await _get('/menu-items');
    return (body['data'] as List)
        .map((json) => MenuItem.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// POST /transactions. Sends only ids and quantities: the server works
  /// out the prices and the total itself.
  Future<Transaction> createTransaction(List<CartLine> lines) async {
    final body = await _post('/transactions', {
      'items': lines.map((line) => line.toJson()).toList(),
    });
    return Transaction.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// POST /transactions/{id}/complete (the customer has paid).
  Future<Transaction> completeTransaction(int id) async {
    final body = await _post('/transactions/$id/complete');
    return Transaction.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// POST /transactions/{id}/cancel.
  Future<Transaction> cancelTransaction(int id) async {
    final body = await _post('/transactions/$id/cancel');
    return Transaction.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// GET /transactions?date=YYYY-MM-DD.
  Future<DailySummary> fetchHistory(String date) async {
    final body = await _get('/transactions', query: {'date': date});
    return DailySummary.fromJson(body['data'] as Map<String, dynamic>);
  }

  // ---------------------------------------------------------------------
  // Private helpers. Every request goes through _get or _post, so the
  // error handling is written once.
  // ---------------------------------------------------------------------

  static const _connectionError =
      'Tidak bisa terhubung ke server. Pastikan server menyala dan '
      'alamatnya benar di lib/config.dart.';

  Map<String, String> _headers({required bool hasBody}) {
    return {
      'Accept': 'application/json',
      if (hasBody) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<dynamic> _get(String path, {Map<String, String>? query}) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    try {
      final response = await _client
          .get(uri, headers: _headers(hasBody: false))
          .timeout(const Duration(seconds: 10));
      return _readBody(response);
    } on http.ClientException {
      throw const ApiException(_connectionError);
    } on TimeoutException {
      throw const ApiException(_connectionError);
    }
  }

  Future<dynamic> _post(String path, [Map<String, dynamic>? body]) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(hasBody: true),
            body: jsonEncode(body ?? {}),
          )
          .timeout(const Duration(seconds: 10));
      return _readBody(response);
    } on http.ClientException {
      throw const ApiException(_connectionError);
    } on TimeoutException {
      throw const ApiException(_connectionError);
    }
  }

  /// Turns a response into decoded JSON, or throws an [ApiException].
  /// The rules are checked in this order.
  dynamic _readBody(http.Response response) {
    final code = response.statusCode;
    final isSuccess = code >= 200 && code < 300;

    // 1. Nothing to read (logout answers 204).
    if (code == 204 || (isSuccess && response.body.isEmpty)) {
      return null;
    }

    // 2. The body is not JSON at all.
    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'Server mengirim respons yang tidak dikenali (HTTP $code).',
        statusCode: code,
      );
    }

    // 3. Success.
    if (isSuccess) return decoded;

    // 4. The token is missing, expired or revoked.
    if (code == 401) {
      throw ApiException(
        'Sesi Anda sudah berakhir. Silakan login lagi.',
        statusCode: code,
      );
    }

    // 5-7. Messages Laravel generates itself are in English, and messages
    //    this project's own controllers generate are in Indonesian. The
    //    status code is what tells them apart, so these three statuses get
    //    our own sentence and the server's "message" is never read.
    if (code == 429) {
      throw ApiException(
        'Terlalu banyak percobaan. Tunggu satu menit, lalu coba lagi.',
        statusCode: code,
      );
    }
    if (code == 404) {
      throw ApiException(
        'Data yang diminta tidak ada di server.',
        statusCode: code,
      );
    }
    if (code >= 500) {
      throw ApiException(
        'Server sedang bermasalah (HTTP $code). '
        'Cek terminal php artisan serve untuk detailnya.',
        statusCode: code,
      );
    }

    // 8. Validation errors: show every sentence under "errors". The
    //    top-level "message" is never used here, because Laravel adds an
    //    English "(and N more errors)" suffix to it.
    if (decoded is Map && decoded['errors'] is Map) {
      final sentences = <String>[];
      for (final list in (decoded['errors'] as Map).values) {
        if (list is List) {
          sentences.addAll(list.map((sentence) => sentence.toString()));
        }
      }
      throw ApiException(sentences.join('\n'), statusCode: code);
    }

    // 9. Any other error that carries its own sentence (for example 409).
    if (decoded is Map && decoded['message'] is String) {
      throw ApiException(decoded['message'] as String, statusCode: code);
    }

    // 10. Nothing useful in the body.
    throw ApiException(
      'Terjadi kesalahan di server (HTTP $code).',
      statusCode: code,
    );
  }
}
