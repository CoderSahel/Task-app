import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:task_app/features/home/cubit/tasks_cubit.dart';
import 'package:task_app/models/task_model.dart';

/// Adds a task, or edits [task] when one is given.
class TaskFormPage extends StatefulWidget {
  static MaterialPageRoute<void> route({TaskModel? task, DateTime? day}) =>
      MaterialPageRoute(
        builder: (_) => TaskFormPage(task: task, day: day),
      );

  final TaskModel? task;

  /// The day a new task starts on.
  final DateTime? day;

  const TaskFormPage({super.key, this.task, this.day});

  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  late final titleController = TextEditingController(text: widget.task?.title);
  late final descriptionController = TextEditingController(
    text: widget.task?.description,
  );
  late DateTime dueAt = widget.task?.dueAt ?? _newDueAt();
  late Color selectedColor =
      widget.task?.color ?? const Color.fromRGBO(246, 222, 194, 1);
  final formKey = GlobalKey<FormState>();
  bool saving = false;

  DateTime _newDueAt() {
    final now = DateTime.now();
    final day = widget.day ?? now;
    return DateTime(day.year, day.month, day.day, now.hour, now.minute);
  }

  Future<void> pickDate() async {
    final now = DateTime.now();
    final last = now.add(const Duration(days: 365));
    final date = await showDatePicker(
      context: context,
      initialDate: dueAt,
      // An older task keeps its date until a new one is picked.
      firstDate: dueAt.isBefore(now) ? dueAt : now,
      lastDate: dueAt.isAfter(last) ? dueAt : last,
    );
    if (date == null || !mounted) return;
    setState(() {
      dueAt = DateTime(
        date.year,
        date.month,
        date.day,
        dueAt.hour,
        dueAt.minute,
      );
    });
  }

  Future<void> pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(dueAt),
    );
    if (time == null || !mounted) return;
    setState(() {
      dueAt = DateTime(
        dueAt.year,
        dueAt.month,
        dueAt.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> save() async {
    if (saving || !formKey.currentState!.validate()) return;
    setState(() => saving = true);

    final cubit = context.read<TasksCubit>();
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    final task = widget.task;
    try {
      if (task == null) {
        await cubit.addTask(
          title: title,
          description: description,
          color: selectedColor,
          dueAt: dueAt,
        );
      } else {
        await cubit.updateTask(
          task.copyWith(
            title: title,
            description: description,
            color: selectedColor,
            dueAt: dueAt,
          ),
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      debugPrint('Saving failed: $error');
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The task could not be saved.')),
      );
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  /// The limits match the API, so the server does not refuse a saved task.
  String? Function(String?) _required(String name, int max) => (value) {
    final length = value?.trim().length ?? 0;
    if (length == 0) return '$name cannot be empty';
    if (length > max) return '$name can have at most $max characters';
    return null;
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.task == null ? 'Add New Task' : 'Edit Task'),
      ),
      body: SingleChildScrollView(
        // Keeps SAVE clear of the phone's navigation bar.
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Form(
          key: formKey,
          child: Column(
            children: [
              TextFormField(
                controller: titleController,
                decoration: const InputDecoration(hintText: 'Title'),
                validator: _required('Title', 200),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: descriptionController,
                decoration: const InputDecoration(hintText: 'Description'),
                maxLines: 4,
                validator: _required('Description', 5000),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: pickDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(DateFormat.yMMMd().format(dueAt)),
                  ),
                  OutlinedButton.icon(
                    onPressed: pickTime,
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(DateFormat.jm().format(dueAt)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ColorPicker(
                heading: const Text('Select color'),
                subheading: const Text('Select a different shade'),
                onColorChanged: (color) =>
                    setState(() => selectedColor = color),
                color: selectedColor,
                pickersEnabled: const {ColorPickerType.wheel: true},
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: saving ? null : save,
                child: const Text(
                  'SAVE',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
