import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/tasks/task_repository.dart';
import '../domain/task_fields.dart';
import '../domain/task_status.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) => TaskRepository());

final tasksControllerProvider =
    NotifierProvider<TasksController, List<TaskWithId>>(TasksController.new);

class TasksController extends Notifier<List<TaskWithId>> {
  final _uuid = const Uuid();

  TaskRepository get _repo => ref.read(taskRepositoryProvider);

  @override
  List<TaskWithId> build() {
    return _repo.getAll();
  }

  void reload() {
    state = _repo.getAll();
  }

  TaskWithId? byId(String id) => _repo.getById(id);

  bool isBlocked(TaskWithId task) {
    final blockedById = task.fields.blockedByTaskId;
    if (blockedById == null) return false;
    final blocker = _repo.getById(blockedById);
    if (blocker == null) return false;
    return blocker.fields.status != TaskStatus.done;
  }

  Future<String> create(TaskFields fields) async {
    final id = _uuid.v4();
    await Future<void>.delayed(const Duration(seconds: 2));
    await _repo.upsert(id: id, fields: fields);
    reload();
    return id;
  }

  Future<void> update({required String id, required TaskFields fields}) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    await _repo.upsert(id: id, fields: fields);
    reload();
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    reload();
  }
}

