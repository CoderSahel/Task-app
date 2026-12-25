import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:task_app/models/user_model.dart';

/// Remembers who is logged in, so the app can open without a connection.
class AuthLocalRepository {
  AuthLocalRepository({this.databasePath});
  final String? databasePath;

  late final Future<Database> _database = _open();

  Future<Database> _open() async {
    return openDatabase(
      databasePath ?? join(await getDatabasesPath(), 'auth.db'),
      version: 3,
      onCreate: (db, _) => _createTable(db),
      onUpgrade: (db, _, _) async {
        // Older versions kept the login token here in plain text.
        await db.execute('DROP TABLE IF EXISTS users');
        await _createTable(db);
      },
    );
  }

  Future<void> _createTable(Database db) => db.execute('''
    CREATE TABLE users(
      id TEXT PRIMARY KEY,
      email TEXT NOT NULL,
      name TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      updatedAt TEXT NOT NULL
    )
  ''');

  Future<void> saveUser(UserModel user) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete('users');
      await txn.insert('users', user.toMap());
    });
  }

  Future<UserModel?> getUser() async {
    final rows = await (await _database).query('users', limit: 1);
    return rows.isEmpty ? null : UserModel.fromMap(rows.first);
  }

  Future<void> clear() async {
    await (await _database).delete('users');
  }
}
