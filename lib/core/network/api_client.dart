import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:task_app/core/constants/constants.dart';

/// The request never got an answer: no connection, or the server is unreachable.
class OfflineException implements Exception {
  const OfflineException();

  @override
  String toString() =>
      "Can't reach the server. Check your connection and try again.";
}

/// The server answered, and the answer was an error.
class ApiException implements Exception {
  final int statusCode;
  final String message;
  const ApiException(this.statusCode, this.message);

  /// The server refused this request. Sending it again will not help.
  bool get isRejected => statusCode >= 400 && statusCode < 500;

  @override
  String toString() => message;
}

/// The login has expired or is not valid.
class SessionExpiredException extends ApiException {
  const SessionExpiredException(String message) : super(401, message);
}

class ApiClient {
  ApiClient({
    http.Client? client,
    this.baseUrl = Constants.backendUri,
    // The free demo server sleeps when idle and can take over a minute to wake.
    this.timeout = const Duration(seconds: 90),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  /// Sends JSON and returns the decoded answer.
  Future<dynamic> send(
    String method,
    String path, {
    String? token,
    Object? body,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['Content-Type'] = 'application/json';
    if (token != null) request.headers['x-auth-token'] = token;
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const OfflineException();
    } on SocketException {
      throw const OfflineException();
    } on http.ClientException {
      throw const OfflineException();
    }

    dynamic answer;
    try {
      answer = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      // A host's own error page is HTML, not JSON.
      throw ApiException(
        response.statusCode >= 400 ? response.statusCode : 502,
        'The server had a problem. Please try again.',
      );
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return answer;

    final message = answer is Map && answer['error'] is String
        ? answer['error'] as String
        : 'The server had a problem. Please try again.';
    if (response.statusCode == 401 && token != null) {
      throw SessionExpiredException(message);
    }
    throw ApiException(response.statusCode, message);
  }
}
