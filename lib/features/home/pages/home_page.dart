import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:task_app/core/constants/utils.dart';
import 'package:task_app/features/auth/cubit/auth_cubit.dart';
import 'package:task_app/features/home/cubit/tasks_cubit.dart';
import 'package:task_app/features/home/pages/task_form_page.dart';
import 'package:task_app/features/home/widgets/date_selector.dart';
import 'package:task_app/features/home/widgets/sync_banner.dart';
import 'package:task_app/features/home/widgets/task_card.dart';
import 'package:task_app/models/task_model.dart';
import 'package:task_app/models/user_model.dart';

class HomePage extends StatefulWidget {
  final UserModel user;
  const HomePage({super.key, required this.user});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final TasksCubit _tasks = context.read<TasksCubit>();
  DateTime selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tasks.start(widget.user);
  }

  @override
  void dispose() {
    _tasks.stop();
    super.dispose();
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  Future<void> _logout() async {
    final waiting = _tasks.state.waiting;
    if (waiting > 0 &&
        !await _confirm(
          'Log out?',
          'Changes not synced yet: $waiting. They stay on this phone and sync '
              'when you log in to this account again.',
          'Log out',
        )) {
      return;
    }
    if (mounted) await context.read<AuthCubit>().logout();
  }

  Future<void> _delete(TaskModel task) async {
    if (await _confirm('Delete task?', task.title, 'Delete')) {
      await _tasks.deleteTask(task);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Tasks"),
        actions: [
          IconButton(
            tooltip: 'Add task',
            onPressed: () =>
                Navigator.push(context, TaskFormPage.route(day: selectedDate)),
            icon: const Icon(CupertinoIcons.add),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: BlocConsumer<TasksCubit, TasksState>(
        listener: (context, state) {
          if (state.status == SyncStatus.sessionExpired) {
            context.read<AuthCubit>().logout(
              message: state.waiting == 0
                  ? 'Your login has expired. Please log in again.'
                  : 'Your login has expired. Log in again to sync the '
                        'changes saved on this phone.',
            );
          }
        },
        builder: (context, state) {
          final all = state.tasks;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final tasks = all
              .where((task) => DateUtils.isSameDay(task.dueAt, selectedDate))
              .toList();

          return Column(
            children: [
              SyncBanner(state: state, onRetry: _tasks.sync),
              DateSelector(
                selectedDate: selectedDate,
                onTap: (date) => setState(() => selectedDate = date),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _tasks.sync,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: tasks.isEmpty ? 1 : tasks.length,
                    itemBuilder: (context, index) => tasks.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(40),
                            child: Text(
                              'No tasks for this day.',
                              textAlign: TextAlign.center,
                            ),
                          )
                        : _buildTask(tasks[index]),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTask(TaskModel task) {
    return Row(
      children: [
        Expanded(
          child: TaskCard(
            color: task.color,
            headerText: task.title,
            descriptionText: task.description,
          ),
        ),
        Container(
          height: 10,
          width: 10,
          decoration: BoxDecoration(
            color: strengthenColor(task.color, 0.69),
            shape: BoxShape.circle,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Column(
            children: [
              Text(
                DateFormat.jm().format(task.dueAt),
                style: const TextStyle(fontSize: 17),
              ),
              if (!task.isSynced)
                const Tooltip(
                  message: 'Not synced yet',
                  child: Icon(Icons.cloud_off, size: 18),
                ),
            ],
          ),
        ),
        PopupMenuButton<void Function()>(
          tooltip: 'Edit or delete',
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: () =>
                  Navigator.push(context, TaskFormPage.route(task: task)),
              child: const Text('Edit'),
            ),
            PopupMenuItem(
              value: () => _delete(task),
              child: const Text('Delete'),
            ),
          ],
        ),
      ],
    );
  }
}
