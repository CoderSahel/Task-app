import 'package:flutter/material.dart';
import 'package:task_app/features/home/cubit/tasks_cubit.dart';

/// Says why the list may not match the server. Hidden when it does.
class SyncBanner extends StatelessWidget {
  final TasksState state;
  final VoidCallback onRetry;
  const SyncBanner({super.key, required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final message = switch (state.status) {
      SyncStatus.offline =>
        "Can't reach the server. Changes are saved on this phone.",
      SyncStatus.failed => 'Not synced. ${state.error}',
      _ => null,
    };
    if (message == null) {
      return SizedBox(
        height: 4,
        child: state.status == SyncStatus.syncing
            ? const LinearProgressIndicator()
            : null,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
