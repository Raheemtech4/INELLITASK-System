import 'package:flutter_test/flutter_test.dart';

import 'package:intellitasksystem/models/task_item.dart';

void main() {
  test('TaskItem serializes and deserializes', () {
    final dueAt = DateTime(2026, 3, 18, 14, 30);
    final task = TaskItem(
      id: 'task-1',
      title: 'Prepare sprint review',
      category: TaskCategory.work,
      dueAt: dueAt,
      isDone: false,
    );

    final json = task.toJson();
    final restored = TaskItem.fromJson(json);

    expect(restored.id, task.id);
    expect(restored.title, task.title);
    expect(restored.category, task.category);
    expect(restored.dueAt.toIso8601String(), task.dueAt.toIso8601String());
    expect(restored.isDone, task.isDone);
  });

  test('TaskItem copyWith updates selected fields', () {
    final original = TaskItem(
      id: 'task-2',
      title: 'Old title',
      category: TaskCategory.study,
      dueAt: DateTime(2026, 3, 20, 10, 0),
      isDone: false,
    );

    final updated = original.copyWith(title: 'Updated title', isDone: true);

    expect(updated.id, original.id);
    expect(updated.title, 'Updated title');
    expect(updated.category, original.category);
    expect(updated.dueAt, original.dueAt);
    expect(updated.isDone, true);
  });
}
