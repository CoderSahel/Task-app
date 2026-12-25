import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:task_app/core/network/api_client.dart';
import 'package:task_app/features/auth/repository/auth_local_repository.dart';
import 'package:task_app/features/home/repository/task_local_repository.dart';
import 'package:task_app/features/home/repository/task_remote_repository.dart';
import 'package:task_app/features/home/repository/task_repository.dart';

import 'fake_server.dart';

void main() {
  late Directory folder;
  late FakeServer server;
  late TaskLocalRepository local;
  late TaskRepository repository;
  final ann = user('ann');
  final bob = user('bob');

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    folder = Directory.systemTemp.createTempSync('task_app_test');
    server = FakeServer();
    local = TaskLocalRepository(databasePath: '${folder.path}/tasks.db');
    repository = TaskRepository(
      local: local,
      remote: TaskRemoteRepository(api: server.api),
    );
  });

  tearDown(() => folder.deleteSync(recursive: true));

  Future<void> add(String title, {String uid = 'ann'}) => repository.addTask(
    uid: uid,
    title: title,
    description: 'd',
    color: const Color(0xFFF6DEC2),
    dueAt: DateTime(2026, 12, 27, 18, 30),
  );

  test('a task made offline is kept, then synced once', () async {
    server.offline = true;
    await add('Buy milk');
    await expectLater(repository.sync(ann), throwsA(isA<OfflineException>()));
    expect((await repository.getTasks('ann')).single.isSynced, false);

    server.offline = false;
    await repository.sync(ann);
    await repository.sync(ann);
    final task = (await repository.getTasks('ann')).single;
    expect(task.isSynced, true);
    expect(task.dueAt, DateTime(2026, 12, 27, 18, 30));
    expect(server.tasks, hasLength(1));
  });

  test('server errors and expired logins are reported, not hidden', () async {
    await add('Buy milk');
    server.failWith = 500;
    await expectLater(
      repository.sync(ann),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
    );
    server.failWith = 401;
    await expectLater(
      repository.sync(ann),
      throwsA(isA<SessionExpiredException>()),
    );
    expect((await repository.getTasks('ann')).single.isSynced, false);
  });

  test('tasks are separated by user', () async {
    await add('Ann task');
    await add('Bob task', uid: 'bob');
    await repository.sync(bob);
    expect((await repository.getTasks('bob')).single.title, 'Bob task');
    expect((await repository.getTasks('ann')).single.isSynced, false);
    expect(server.tasks.values.single['uid'], 'bob');
  });

  test('edits and offline deletes reach the server', () async {
    await add('One');
    await add('Two');
    await repository.sync(ann);
    final tasks = await repository.getTasks('ann');

    server.offline = true;
    await repository.updateTask(tasks[0].copyWith(title: 'Changed'));
    await repository.deleteTask(tasks[1]);
    expect((await repository.getTasks('ann')).single.title, 'Changed');

    server.offline = false;
    await repository.sync(ann);
    expect(server.tasks.values.single['title'], 'Changed');
    expect((await repository.getTasks('ann')).single.title, 'Changed');
  });

  test('deleting a task the server never had works', () async {
    await add('Never sent');
    await repository.deleteTask((await repository.getTasks('ann')).single);
    await repository.sync(ann);
    expect(await local.getDeletedTasks('ann'), isEmpty);
  });

  test('an edit made during a sync is not lost', () async {
    await add('First');
    server.duringSync = () async {
      server.duringSync = null;
      final task = (await repository.getTasks('ann')).single;
      await repository.updateTask(task.copyWith(title: 'Second'));
    };
    await repository.sync(ann);
    final task = (await repository.getTasks('ann')).single;
    expect(task.title, 'Second');
    expect(task.isSynced, false);
    await repository.sync(ann);
    expect(server.tasks.values.single['title'], 'Second');
  });

  test('one refused task does not block the others', () async {
    await add('Fine');
    await add('x' * 201);
    await expectLater(
      repository.sync(ann),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('Too long'),
        ),
      ),
    );
    expect(server.tasks.values.single['title'], 'Fine');
    expect(await local.getUnsyncedTasks('ann'), hasLength(1));
  });

  test('a database from the first version is upgraded', () async {
    final path = '${folder.path}/old.db';
    final old = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE tasks(id TEXT PRIMARY KEY,
          title TEXT NOT NULL, description TEXT NOT NULL, uid TEXT NOT NULL,
          dueAt TEXT NOT NULL, hexColor TEXT NOT NULL,
          createdAt TEXT NOT NULL, updatedAt TEXT NOT NULL)''');
        await db.insert('tasks', {
          'id': '1',
          'title': 'Old',
          'description': '',
          'uid': 'ann',
          'dueAt': '2025-08-01T00:00:00.000',
          'hexColor': 'f6dec2',
          'createdAt': '2025-08-01T00:00:00.000',
          'updatedAt': '2025-08-01T00:00:00.000',
        });
      },
    );
    await old.close();
    final tasks = await TaskLocalRepository(databasePath: path).getTasks('ann');
    expect(tasks.single.title, 'Old');
    expect(tasks.single.isSynced, true);
  });

  test('only the last user is remembered, without the token', () async {
    final accounts = AuthLocalRepository(
      databasePath: '${folder.path}/auth.db',
    );
    await accounts.saveUser(ann);
    await accounts.saveUser(bob);
    final saved = await accounts.getUser();
    expect(saved!.id, 'bob');
    expect(saved.token, isEmpty);
  });
}
