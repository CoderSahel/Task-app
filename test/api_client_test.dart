import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_app/core/network/api_client.dart';

void main() {
  ApiClient answering(Future<http.Response> Function() answer) => ApiClient(
    client: MockClient((_) => answer()),
    timeout: const Duration(milliseconds: 50),
  );
  ApiClient status(int code, String body) =>
      answering(() async => http.Response(body, code));

  test('no connection and no answer count as offline', () {
    expect(
      answering(() => throw const SocketException('x')).send('GET', '/'),
      throwsA(isA<OfflineException>()),
    );
    expect(
      answering(() => throw http.ClientException('x')).send('GET', '/'),
      throwsA(isA<OfflineException>()),
    );
    expect(
      answering(() => Completer<http.Response>().future).send('GET', '/'),
      throwsA(isA<OfflineException>()),
    );
  });

  test('a server error is not offline', () {
    expect(
      status(500, '{"error":"Broken"}').send('GET', '/'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', 'Broken')
            .having((e) => e.isRejected, 'isRejected', false),
      ),
    );
    expect(
      status(503, '<html>').send('GET', '/'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 503)),
    );
  });

  test('401 means an expired login only when a token was sent', () {
    const body = '{"error":"Incorrect email or password!"}';
    expect(
      status(401, body).send('GET', '/', token: 't'),
      throwsA(isA<SessionExpiredException>()),
    );
    expect(
      status(401, body).send('POST', '/auth/login'),
      throwsA(
        allOf(isA<ApiException>(), isNot(isA<SessionExpiredException>())),
      ),
    );
  });
}
