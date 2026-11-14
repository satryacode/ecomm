/// An error the cashier can read. Every ApiException message is a finished
/// Indonesian sentence, so a screen can show it as it is.
class ApiException implements Exception {
  final String message;

  /// The HTTP status, or null when the request never reached the server.
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
