import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/drafts/task_draft_repository.dart';
import '../domain/task_fields.dart';
import '../domain/task_status.dart';
import '../state/tasks_controller.dart';

class TaskEditorScreen extends ConsumerStatefulWidget {
  const TaskEditorScreen({super.key, this.taskId});
  final String? taskId;

  @override
  ConsumerState<TaskEditorScreen> createState() => _TaskEditorScreenState();
}

class _TaskEditorScreenState extends ConsumerState<TaskEditorScreen> {
  final _draftRepo = TaskDraftRepository();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  TaskStatus _status = TaskStatus.todo;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 1));
  String? _blockedByTaskId;

  bool _saving = false;
  StreamSubscription<void>? _draftSub;

  bool get _isEditing => widget.taskId != null;

  @override
  void initState() {
    super.initState();

    final tasksController = ref.read(tasksControllerProvider.notifier);

    if (_isEditing) {
      final existing = tasksController.byId(widget.taskId!);
      if (existing != null) {
        _hydrateFromFields(existing.fields);
      }
    } else {
      final draft = _draftRepo.readDraft();
      if (draft != null) {
        _hydrateFromDraft(draft);
      }
    }

    _titleController.addListener(_persistDraftIfNeeded);
    _descriptionController.addListener(_persistDraftIfNeeded);
  }

  void _hydrateFromFields(TaskFields fields) {
    _titleController.text = fields.title;
    _descriptionController.text = fields.description;
    _dueDate = fields.dueDate;
    _status = fields.status;
    _blockedByTaskId = fields.blockedByTaskId;
  }

  void _hydrateFromDraft(Map<String, dynamic> draft) {
    _titleController.text = (draft['title'] as String?) ?? '';
    _descriptionController.text = (draft['description'] as String?) ?? '';
    final due = draft['dueDate'] as String?;
    _dueDate = due == null ? _dueDate : DateTime.tryParse(due) ?? _dueDate;
    final status = draft['status'] as String?;
    _status = status == null ? _status : TaskStatus.fromLabel(status);
    _blockedByTaskId = draft['blockedByTaskId'] as String?;
  }

  void _persistDraftIfNeeded() {
    if (_isEditing) return;
    _draftSub?.cancel();
    _draftSub = Stream<void>.value(null)
        .asyncMap((_) async {
          await _draftRepo.writeDraft(_currentDraftMap());
        })
        .listen((_) {});
  }

  Map<String, dynamic> _currentDraftMap() => {
        'title': _titleController.text,
        'description': _descriptionController.text,
        'dueDate': _dueDate.toIso8601String(),
        'status': _status.label,
        'blockedByTaskId': _blockedByTaskId,
      };

  @override
  void dispose() {
    _draftSub?.cancel();
    _titleController
      ..removeListener(_persistDraftIfNeeded)
      ..dispose();
    _descriptionController
      ..removeListener(_persistDraftIfNeeded)
      ..dispose();
    super.dispose();
  }

  bool get _canSave {
    if (_saving) return false;
    if (_titleController.text.trim().isEmpty) return false;
    if (_descriptionController.text.trim().isEmpty) return false;
    return true;
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate.isBefore(now) ? now : _dueDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() => _dueDate = DateTime(picked.year, picked.month, picked.day));
    _persistDraftIfNeeded();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);

    final fields = TaskFields(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      dueDate: _dueDate,
      status: _status,
      blockedByTaskId: _blockedByTaskId,
    );

    final controller = ref.read(tasksControllerProvider.notifier);

    try {
      if (_isEditing) {
        await controller.update(id: widget.taskId!, fields: fields);
      } else {
        await controller.create(fields);
        await _draftRepo.clearDraft();
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksControllerProvider);
    final others = tasks.where((t) => t.id != widget.taskId).toList()
      ..sort((a, b) => a.fields.title.toLowerCase().compareTo(b.fields.title.toLowerCase()));

    final dueText = DateFormat('EEE, d MMM yyyy').format(_dueDate);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit task' : 'New task'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          TextField(
            controller: _titleController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Title',
              hintText: 'e.g., Prepare release notes',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'What needs to be done?',
              alignLabelWithHint: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<TaskStatus>(
                  value: _status,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    prefixIcon: Icon(Icons.flag_rounded),
                  ),
                  items: TaskStatus.values
                      .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (v) {
                          if (v == null) return;
                          setState(() => _status = v);
                          _persistDraftIfNeeded();
                        },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _saving ? null : _pickDueDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Due date',
                      prefixIcon: Icon(Icons.event_rounded),
                    ),
                    child: Text(
                      dueText,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            value: _blockedByTaskId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Blocked by (optional)',
              prefixIcon: Icon(Icons.link_rounded),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Not blocked'),
              ),
              ...others.map(
                (t) => DropdownMenuItem<String?>(
                  value: t.id,
                  child: Text(t.fields.title),
                ),
              ),
            ],
            onChanged: _saving
                ? null
                : (v) {
                    setState(() => _blockedByTaskId = v);
                    _persistDraftIfNeeded();
                  },
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _canSave ? _save : null,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_rounded),
            label: Text(_saving ? 'Saving…' : 'Save'),
          ),
          const SizedBox(height: 10),
          if (!_isEditing)
            Text(
              'Drafts are saved automatically if you leave this screen.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54),
            ),
        ],
      ),
    );
  }
}

