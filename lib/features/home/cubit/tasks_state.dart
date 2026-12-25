part of 'tasks_cubit.dart';

enum SyncStatus {
  syncing,
  synced,

  /// No answer from the server. Changes wait on the phone.
  offline,

  /// The server answered with an error.
  failed,

  /// The login is no longer valid.
  sessionExpired,
}

class TasksState {
  /// Null until the phone's own list has been read.
  final List<TaskModel>? tasks;
  final SyncStatus status;

  /// The server's explanation when [status] is [SyncStatus.failed].
  final String? error;

  const TasksState({this.tasks, this.status = SyncStatus.syncing, this.error});

  int get waiting => tasks?.where((task) => !task.isSynced).length ?? 0;
}
