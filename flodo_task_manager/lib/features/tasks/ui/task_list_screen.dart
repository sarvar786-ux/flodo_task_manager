import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/task_fields.dart';
import '../domain/task_status.dart';
import '../state/tasks_controller.dart';
import 'task_editor_screen.dart';
import 'widgets/highlighted_text.dart';

class TaskListScreen extends ConsumerStatefulWidget {
  const TaskListScreen({super.key});

  @override
  ConsumerState<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends ConsumerState<TaskListScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  String _searchQuery = '';
  TaskStatus? _filterStatus;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() => _searchQuery = _searchController.text);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksControllerProvider);
    final controller = ref.read(tasksControllerProvider.notifier);

    final normalizedQuery = _searchQuery.trim().toLowerCase();
    final filtered = tasks.where((t) {
      final matchesQuery = normalizedQuery.isEmpty ||
          t.fields.title.toLowerCase().contains(normalizedQuery);
      final matchesStatus = _filterStatus == null || t.fields.status == _filterStatus;
      return matchesQuery && matchesStatus;
    }).toList();

    filtered.sort((a, b) => a.fields.dueDate.compareTo(b.fields.dueDate));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [
          IconButton(
            tooltip: 'New task',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TaskEditorScreen()),
              );
            },
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    hintText: 'Search by title…',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _StatusFilter(
                        value: _filterStatus,
                        onChanged: (v) => setState(() => _filterStatus = v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${filtered.length}/${tasks.length}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.black54,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: filtered.isEmpty
                ? const _EmptyState()
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final task = filtered[index];
                      final blocked = controller.isBlocked(task);
                      return _TaskCard(
                        task: task,
                        blocked: blocked,
                        query: _searchQuery,
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TaskEditorScreen(taskId: task.id),
                            ),
                          );
                        },
                        onDelete: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: const Text('Delete task?'),
                              content: Text('Delete "${task.fields.title}" permanently?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.of(context).pop(true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await controller.delete(task.id);
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.blocked,
    required this.query,
    required this.onTap,
    required this.onDelete,
  });

  final TaskWithId task;
  final bool blocked;
  final String query;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat('EEE, d MMM').format(task.fields.dueDate);
    final statusColor = switch (task.fields.status) {
      TaskStatus.todo => const Color(0xFF2563EB),
      TaskStatus.inProgress => const Color(0xFFF59E0B),
      TaskStatus.done => const Color(0xFF16A34A),
    };

    final content = Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: HighlightedText(
                  text: task.fields.title,
                  query: query,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withOpacity(0.25)),
                ),
                child: Text(
                  task.fields.status.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (value) {
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            task.fields.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black87),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.event_rounded, size: 18, color: Colors.black54),
              const SizedBox(width: 6),
              Text(
                dateText,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: Colors.black54,
                    ),
              ),
              if (blocked) ...[
                const SizedBox(width: 12),
                Icon(Icons.lock_rounded, size: 18, color: Colors.black45),
                const SizedBox(width: 6),
                Text(
                  'Blocked',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.black45,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return Opacity(
      opacity: blocked ? 0.55 : 1,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({required this.value, required this.onChanged});

  final TaskStatus? value;
  final ValueChanged<TaskStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<TaskStatus?>(
      value: value,
      isExpanded: true,
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.filter_alt_rounded),
        hintText: 'Filter by status',
      ),
      items: [
        const DropdownMenuItem<TaskStatus?>(
          value: null,
          child: Text('All statuses'),
        ),
        ...TaskStatus.values.map(
          (s) => DropdownMenuItem<TaskStatus?>(
            value: s,
            child: Text(s.label),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.checklist_rounded, size: 52, color: Colors.black26),
            const SizedBox(height: 14),
            Text(
              'No tasks yet',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap + to create your first task.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

