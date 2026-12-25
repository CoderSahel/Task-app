import 'package:task_app/core/network/api_client.dart';
import 'package:task_app/models/task_model.dart';

class TaskRemoteRepository {
  TaskRemoteRepository({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  /// The most tasks the API accepts in one sync.
  static const maxBatch = 500;

  Future<List<TaskModel>> getTasks(String token) async {
    final List<dynamic> tasks = await _api.send('GET', '/tasks', token: token);
    return [for (final task in tasks) TaskModel.fromMap(task)];
  }

  /// Creates or updates tasks by id, so sending the same list twice is safe.
  Future<void> saveTasks(String token, List<TaskModel> tasks) async {
    await _api.send(
      'POST',
      '/tasks/sync',
      token: token,
      body: [for (final task in tasks) task.toApi()],
    );
  }

  Future<void> deleteTask(String token, String id) async {
    try {
      await _api.send('DELETE', '/tasks', token: token, body: {'taskId': id});
    } on ApiException catch (error) {
      // Already gone, or it never reached the server.
      if (error.statusCode != 404) rethrow;
    }
  }
}
