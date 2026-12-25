import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:task_app/core/network/api_client.dart';
import 'package:task_app/features/home/repository/task_repository.dart';
import 'package:task_app/models/task_model.dart';
import 'package:task_app/models/user_model.dart';

part 'tasks_state.dart';

class TasksCubit extends Cubit<TasksState> {
  TasksCubit({
    TaskRepository? repository,
    Stream<List<ConnectivityResult>>? connectivity,
  }) : _repository = repository ?? TaskRepository(),
       _connectivity = connectivity ?? Connectivity().onConnectivityChanged,
       super(const TasksState());

  final TaskRepository _repository;
  final Stream<List<ConnectivityResult>> _connectivity;

  UserModel? _user;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Future<void>? _running;
  bool _syncAgain = false;

  /// Shows the user's tasks and keeps them synced until [stop].
  Future<void> start(UserModel user) async {
    stop();
    _user = user;
    emit(const TasksState());
    _subscription = _connectivity.listen((results) {
      // Any kind of connection will do: Wi-Fi, mobile data, a cable or a VPN.
      if (results.any((result) => result != ConnectivityResult.none)) sync();
    });
    await _show(user, SyncStatus.syncing);
    await sync();
  }

  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _user = null;
  }

  Future<void> addTask({
    required String title,
    required String description,
    required Color color,
    required DateTime dueAt,
  }) => _change(
    (user) => _repository.addTask(
      uid: user.id,
      title: title,
      description: description,
      color: color,
      dueAt: dueAt,
    ),
  );

  Future<void> updateTask(TaskModel task) =>
      _change((_) => _repository.updateTask(task));

  Future<void> deleteTask(TaskModel task) =>
      _change((_) => _repository.deleteTask(task));

  /// Returns once the change is saved on the phone. The sync goes on after.
  Future<void> _change(Future<void> Function(UserModel user) save) async {
    final user = _user;
    if (user == null) return;
    await save(user);
    await _show(user, SyncStatus.syncing);
    unawaited(sync());
  }

  /// Runs one sync at a time. A call during a sync makes it run once more, so
  /// that changes made meanwhile are sent too.
  Future<void> sync() {
    if (_running != null) {
      _syncAgain = true;
      return _running!;
    }
    return _running = _syncLoop().whenComplete(() => _running = null);
  }

  Future<void> _syncLoop() async {
    do {
      _syncAgain = false;
      final user = _user;
      if (user == null) return;
      await _show(user, SyncStatus.syncing);
      try {
        await _repository.sync(user);
        await _show(user, SyncStatus.synced);
      } on OfflineException {
        await _show(user, SyncStatus.offline);
      } on SessionExpiredException {
        await _show(user, SyncStatus.sessionExpired);
      } on ApiException catch (error) {
        await _show(user, SyncStatus.failed, error.message);
      } catch (error) {
        debugPrint('Sync failed: $error');
        await _show(user, SyncStatus.failed, 'Something went wrong.');
      }
    } while (_syncAgain);
  }

  Future<void> _show(UserModel user, SyncStatus status, [String? error]) async {
    final tasks = await _repository.getTasks(user.id);
    // Someone else may have logged in while this was running.
    if (isClosed || !identical(_user, user)) return;
    emit(TasksState(tasks: tasks, status: status, error: error));
  }

  @override
  Future<void> close() {
    stop();
    return super.close();
  }
}
