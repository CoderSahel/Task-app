import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:task_app/core/network/api_client.dart';
import 'package:task_app/features/home/repository/task_local_repository.dart';
import 'package:task_app/features/home/repository/task_remote_repository.dart';
import 'package:task_app/models/task_model.dart';
import 'package:task_app/models/user_model.dart';
import 'package:uuid/uuid.dart';

/// Every change is saved on the phone first, then sent to the server by [sync].
class TaskRepository {
  TaskRepository({TaskLocalRepository? local, TaskRemoteRepository? remote})
    : _local = local ?? TaskLocalRepository(),
      _remote = remote ?? TaskRemoteRepository();

  final TaskLocalRepository _local;
  final TaskRemoteRepository _remote;

  Future<List<TaskModel>> getTasks(String uid) => _local.getTasks(uid);

  Future<void> addTask({
    required String uid,
    required String title,
    required String description,
    required Color color,
    required DateTime dueAt,
  }) async {
    final now = DateTime.now();
    await _local.saveTask(
      TaskModel(
        id: const Uuid().v4(),
        uid: uid,
        title: title,
        description: description,
        createdAt: now,
        updatedAt: now,
        dueAt: dueAt,
        color: color,
        isSynced: false,
      ),
    );
  }

  Future<void> updateTask(TaskModel task) => _local.saveTask(
    task.copyWith(updatedAt: DateTime.now(), isSynced: false),
  );

  Future<void> deleteTask(TaskModel task) =>
      _local.saveTask(task.copyWith(isDeleted: true, isSynced: false));

  /// Sends waiting changes, then loads the server's list.
  ///
  /// Throws [OfflineException], [SessionExpiredException] or [ApiException].
  /// Anything that was not sent stays on the phone for the next sync.
  Future<void> sync(UserModel user) async {
    for (final task in await _local.getDeletedTasks(user.id)) {
      await _remote.deleteTask(user.token, task.id);
      await _local.removeTask(task.id);
    }

    ApiException? rejected;
    final unsynced = await _local.getUnsyncedTasks(user.id);
    const size = TaskRemoteRepository.maxBatch;
    for (var start = 0; start < unsynced.length; start += size) {
      final batch = unsynced.sublist(start, min(start + size, unsynced.length));
      try {
        await _send(user.token, batch);
      } on SessionExpiredException {
        rethrow;
      } on ApiException catch (error) {
        if (!error.isRejected) rethrow;
        // One bad task fails the whole batch, so send them one at a time.
        for (final task in batch) {
          try {
            await _send(user.token, [task]);
          } on SessionExpiredException {
            rethrow;
          } on ApiException catch (error) {
            if (!error.isRejected) rethrow;
            rejected = ApiException(
              error.statusCode,
              'The server refused "${task.title}": ${error.message}',
            );
          }
        }
      }
    }

    await _local.replaceSynced(user.id, await _remote.getTasks(user.token));
    if (rejected != null) throw rejected;
  }

  Future<void> _send(String token, List<TaskModel> tasks) async {
    await _remote.saveTasks(token, tasks);
    await _local.markSynced(tasks);
  }
}
