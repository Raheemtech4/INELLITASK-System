enum TaskCategory { study, work, travel, personal, health, finance, other }

enum TaskStatus { completed, active, incomplete }

class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.category,
    required this.dueAt,
    required this.isDone,
  });

  final String id;
  final String title;
  final TaskCategory category;
  final DateTime dueAt;
  final bool isDone;

  TaskItem copyWith({
    String? id,
    String? title,
    TaskCategory? category,
    DateTime? dueAt,
    bool? isDone,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      dueAt: dueAt ?? this.dueAt,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'category': category.name,
      'dueAt': dueAt.toIso8601String(),
      'isDone': isDone,
    };
  }

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final categoryName =
        (json['category'] as String?) ?? TaskCategory.other.name;
    final category = TaskCategory.values.firstWhere(
      (value) => value.name == categoryName,
      orElse: () => TaskCategory.other,
    );

    final dueAt =
        DateTime.tryParse((json['dueAt'] as String?) ?? '') ?? DateTime.now();

    return TaskItem(
      id:
          json['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title']?.toString() ?? 'Task',
      category: category,
      dueAt: dueAt,
      isDone: json['isDone'] == true,
    );
  }
}

