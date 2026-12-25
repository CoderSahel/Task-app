import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:task_app/models/task_model.dart';

/// Tasks saved on the phone. Every query is limited to one user.
class TaskLocalRepository {
  TaskLocalRepository({this.databasePath});
  final String? databasePath;

  late final Future<Database> _database = _open();

  Future<Database> _open() async {
    return openDatabase(
      databasePath ?? join(await getDatabasesPath(), 'tasks.db'),
      version: 5,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE tasks(
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          description TEXT NOT NULL,
          uid TEXT NOT NULL,
          dueAt TEXT NOT NULL,
          hexColor TEXT NOT NULL,
          createdAt TEXT NOT NULL,
          updatedAt TEXT NOT NULL,
          isSynced INTEGER NOT NULL DEFAULT 1,
          isDeleted INTEGER NOT NULL DEFAULT 0
        )
      '''),
      onUpgrade: (db, _, _) async {
        final columns = await db.rawQuery('PRAGMA table_info(tasks)');
        final names = columns.map((column) => column['name']).toSet();
        // SQLite only adds a NOT NULL column when it has a default.
        if (!names.contains('isSynced')) {
          await db.execute(
            'ALTER TABLE tasks ADD COLUMN isSynced INTEGER NOT NULL DEFAULT 1',
          );
        }
        if (!names.contains('isDeleted')) {
          await db.execute(
            'ALTER TABLE tasks ADD COLUMN isDeleted INTEGER NOT NULL DEFAULT 0',
          );
        }
      },
    );
  }

  Future<void> saveTask(TaskModel task) async {
    await (await _database).insert(
      'tasks',
      task.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<TaskModel>> getTasks(String uid) =>
      _query('uid = ? AND isDeleted = 0', uid);

  /// New or edited tasks that the server does not have yet.
  Future<List<TaskModel>> getUnsyncedTasks(String uid) =>
      _query('uid = ? AND isDeleted = 0 AND isSynced = 0', uid);

  Future<List<TaskModel>> getDeletedTasks(String uid) =>
      _query('uid = ? AND isDeleted = 1', uid);

  Future<List<TaskModel>> _query(String where, String uid) async {
    final rows = await (await _database).query(
      'tasks',
      where: where,
      whereArgs: [uid],
      orderBy: 'dueAt',
    );
    return rows.map(TaskModel.fromMap).toList();
  }

  /// Marks the exact copies that were sent. A task edited while the request was
  /// running has a newer time, so it stays unsynced.
  Future<void> markSynced(List<TaskModel> sent) async {
    final batch = (await _database).batch();
    for (final task in sent) {
      batch.update(
        'tasks',
        {'isSynced': 1},
        where: 'id = ? AND updatedAt = ? AND isDeleted = 0',
        whereArgs: [task.id, task.toRow()['updatedAt']],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> removeTask(String id) async {
    await (await _database).delete('tasks', where: 'id = ?', whereArgs: [id]);
  }

  /// Replaces the user's synced tasks with the server's list. Changes that are
  /// still waiting to be sent are kept.
  Future<void> replaceSynced(String uid, List<TaskModel> fromServer) async {
    await (await _database).transaction((txn) async {
      await txn.delete(
        'tasks',
        where: 'uid = ? AND isSynced = 1 AND isDeleted = 0',
        whereArgs: [uid],
      );
      for (final task in fromServer) {
        await txn.insert(
          'tasks',
          task.toRow(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }
}
