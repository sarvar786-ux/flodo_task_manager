enum TaskStatus {
  todo('To-Do'),
  inProgress('In Progress'),
  done('Done');

  const TaskStatus(this.label);
  final String label;

  static TaskStatus fromLabel(String label) {
    return TaskStatus.values.firstWhere(
      (e) => e.label == label,
      orElse: () => TaskStatus.todo,
    );
  }
}

