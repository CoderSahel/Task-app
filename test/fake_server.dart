import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_app/core/network/api_client.dart';
import 'package:task_app/models/user_model.dart';

/// A small stand-in for task-app-backend, following its README and routes.
class FakeServer {
  final tasks = <String, Map<String, dynamic>>{};
  final requests = <String>[];

  bool offline = false;

  /// Answers every request with this status when set.
  int? failWith;

  /// Runs while a sync request is on its way.
  Future<void> Function()? duringSync;

  late final api = ApiClient(
    client: MockClient(_answer),
    baseUrl: 'http://server',
  );

  Future<http.Response> _answer(http.Request request) async {
    requests.add('${request.method} ${request.url.path}');
    if (offline) throw const SocketException('no route');
    if (failWith != null) return _json(failWith!, {'error': 'Server said no.'});

    // The token is the user's id here.
    final uid = request.headers['x-auth-token'];
    switch ('${request.method} ${request.url.path}') {
      case 'GET /tasks':
        return _json(200, [
          for (final task in tasks.values)
            if (task['uid'] == uid) task,
        ]);
      case 'POST /tasks/sync':
        final List<dynamic> sent = jsonDecode(request.body);
        if (sent.any((task) => task['title'].length > 200)) {
          return _json(400, {'error': 'title: Too long'});
        }
        for (final task in sent) {
          final old = tasks[task['id']];
          if (old == null ||
              old['updatedAt'].compareTo(task['updatedAt']) <= 0) {
            tasks[task['id']] = {...task, 'uid': uid};
          }
        }
        await duringSync?.call();
        return _json(201, sent);
      case 'DELETE /tasks':
        final removed = tasks.remove(jsonDecode(request.body)['taskId']);
        return removed == null
            ? _json(404, {'error': 'Task not found.'})
            : _json(200, true);
      case 'POST /auth/login':
        return _json(400, {'error': 'Incorrect email or password!'});
    }
    return _json(404, {'error': 'Not found.'});
  }

  http.Response _json(int status, Object body) =>
      http.Response(jsonEncode(body), status);
}

UserModel user(String id) => UserModel(
  id: id,
  email: '$id@example.com',
  name: id,
  token: id,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);
