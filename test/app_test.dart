import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_app/core/services/token_storage.dart';
import 'package:task_app/features/auth/cubit/auth_cubit.dart';
import 'package:task_app/features/auth/repository/auth_local_repository.dart';
import 'package:task_app/features/auth/repository/auth_remote_repository.dart';
import 'package:task_app/features/home/cubit/tasks_cubit.dart';
import 'package:task_app/features/home/repository/task_local_repository.dart';
import 'package:task_app/features/home/repository/task_remote_repository.dart';
import 'package:task_app/features/home/repository/task_repository.dart';
import 'package:task_app/main.dart';
import 'package:task_app/models/task_model.dart';
import 'package:task_app/models/user_model.dart';

import 'fake_server.dart';

class MemoryTokens extends TokenStorage {
  String? token;
  MemoryTokens(this.token);
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String token) async => this.token = token;
  @override
  Future<void> clear() async => token = null;
}

class MemoryAccounts extends AuthLocalRepository {
  UserModel? saved;
  MemoryAccounts(this.saved);
  @override
  Future<UserModel?> getUser() async => saved;
  @override
  Future<void> saveUser(UserModel user) async => saved = user;
  @override
  Future<void> clear() async => saved = null;
}

/// SQLite needs real time to pass, which widget tests do not allow.
class MemoryTasks extends TaskLocalRepository {
  final rows = <String, TaskModel>{};
  @override
  Future<void> saveTask(TaskModel task) async => rows[task.id] = task;
  @override
  Future<List<TaskModel>> getTasks(String uid) async => [
    ...rows.values.where((t) => t.uid == uid && !t.isDeleted),
  ];
  @override
  Future<List<TaskModel>> getUnsyncedTasks(String uid) async => [
    ...(await getTasks(uid)).where((t) => !t.isSynced),
  ];
  @override
  Future<List<TaskModel>> getDeletedTasks(String uid) async => [
    ...rows.values.where((t) => t.uid == uid && t.isDeleted),
  ];
  @override
  Future<void> markSynced(List<TaskModel> sent) async {
    for (final task in sent) {
      rows[task.id] = task.copyWith(isSynced: true);
    }
  }

  @override
  Future<void> removeTask(String id) async => rows.remove(id);
  @override
  Future<void> replaceSynced(String uid, List<TaskModel> fromServer) async {
    rows.removeWhere((_, t) => t.uid == uid && t.isSynced);
    for (final task in fromServer) {
      rows.putIfAbsent(task.id, () => task);
    }
  }
}

void main() {
  late FakeServer server;
  late MemoryTokens tokens;
  late StreamController<List<ConnectivityResult>> network;

  Future<void> open(WidgetTester tester, {String? loggedInAs}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server = FakeServer();
    tokens = MemoryTokens(loggedInAs);
    network = StreamController.broadcast();
    addTearDown(network.close);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => AuthCubit(
              remote: AuthRemoteRepository(api: server.api),
              local: MemoryAccounts(
                loggedInAs == null ? null : user(loggedInAs),
              ),
              tokens: tokens,
            ),
          ),
          BlocProvider(
            create: (_) => TasksCubit(
              repository: TaskRepository(
                local: MemoryTasks(),
                remote: TaskRemoteRepository(api: server.api),
              ),
              connectivity: network.stream,
            ),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> addTask(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), title);
    await tester.enterText(find.byType(TextFormField).at(1), 'Details');
    await tester.ensureVisible(find.text('SAVE'));
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();
  }

  testWidgets('passwords are hidden, checked, and login errors shown', (
    tester,
  ) async {
    await open(tester);
    EditableText password() => tester.widget(find.byType(EditableText).last);
    expect(password().obscureText, true);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(password().obscureText, false);

    await tester.enterText(find.byType(TextFormField).last, 'seven77');
    await tester.tap(find.text('SIGN UP'));
    await tester.pump();
    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Already have', findRichText: true));
    await tester.pumpAndSettle();
    expect(password().obscureText, true);
    await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
    await tester.enterText(find.byType(TextFormField).last, 'wrong');
    await tester.tap(find.text('LOGIN'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect email or password!'), findsOneWidget);
  });

  testWidgets('the whole week and the Save button stay visible', (
    tester,
  ) async {
    await open(tester, loggedInAs: 'ann');
    tester.view.physicalSize = const Size(384, 832);
    tester.view.padding = const FakeViewPadding(top: 40, bottom: 48);
    await tester.pumpAndSettle();
    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(tester.getRect(find.text(day)).right, lessThan(384));
    }

    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    final save = find.widgetWithText(ElevatedButton, 'SAVE');
    expect(tester.getRect(save).bottom, lessThanOrEqualTo(832 - 48));
  });

  testWidgets('an offline task syncs when mobile data returns', (tester) async {
    await open(tester, loggedInAs: 'ann');
    server.offline = true;
    await addTask(tester, 'Buy milk');
    expect(find.text('Buy milk'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    expect(find.textContaining("Can't reach the server"), findsOneWidget);

    server.offline = false;
    network.add([ConnectivityResult.mobile]);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.cloud_off), findsNothing);
    expect(server.tasks, hasLength(1));
  });

  testWidgets('a task can be edited and deleted', (tester) async {
    await open(tester, loggedInAs: 'ann');
    await addTask(tester, 'Buy milk');

    await tester.tap(find.byTooltip('Edit or delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Buy bread');
    await tester.ensureVisible(find.text('SAVE'));
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();
    expect(server.tasks.values.single['title'], 'Buy bread');

    await tester.tap(find.byTooltip('Edit or delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('No tasks for this day.'), findsOneWidget);
    expect(server.tasks, isEmpty);
  });

  testWidgets('a server error says so', (tester) async {
    await open(tester, loggedInAs: 'ann');
    server.failWith = 500;
    await addTask(tester, 'Buy milk');
    expect(find.text('Not synced. Server said no.'), findsOneWidget);
  });

  testWidgets('an expired login goes to the login page', (tester) async {
    await open(tester, loggedInAs: 'ann');
    server.failWith = 401;
    await addTask(tester, 'Buy milk');
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.textContaining('Your login has expired'), findsOneWidget);
    expect(tokens.token, isNull);
  });

  testWidgets('logging out warns about waiting changes', (tester) async {
    await open(tester, loggedInAs: 'ann');
    server.offline = true;
    await addTask(tester, 'Buy milk');
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not synced yet: 1'), findsOneWidget);
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
    expect(tokens.token, isNull);
    expect(network.hasListener, false);
  });
}
