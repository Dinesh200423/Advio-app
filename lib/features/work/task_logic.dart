import '../../domain/entities.dart';
import '../../domain/enums.dart';

enum TaskView {
  open('Open'),
  today('Today'),
  overdue('Overdue'),
  upcoming('Upcoming'),
  done('Done');

  const TaskView(this.label);
  final String label;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

bool inView(Task t, TaskView view, DateTime now) {
  final today = _day(now);
  final isDone = t.status == TaskStatus.completed;
  switch (view) {
    case TaskView.done:
      return isDone;
    case TaskView.open:
      return !isDone;
    case TaskView.overdue:
      return t.isOverdue(now);
    case TaskView.today:
      return !isDone && t.due != null && _day(t.due!) == today;
    case TaskView.upcoming:
      return !isDone && t.due != null && _day(t.due!).isAfter(today);
  }
}

/// Earliest due date first, tasks without a date last, and the more urgent first when dates tie.
int compareTasks(Task a, Task b) {
  if (a.due == null && b.due != null) return 1;
  if (a.due != null && b.due == null) return -1;
  if (a.due != null && b.due != null) {
    final byDate = _day(a.due!).compareTo(_day(b.due!));
    if (byDate != 0) return byDate;
  }
  return b.priority.index.compareTo(a.priority.index);
}

/// How far along a project is, from its milestones. Null when it has none.
({int done, int total})? milestoneProgress(Project p) {
  if (p.milestones.isEmpty) return null;
  return (done: p.milestones.where((m) => m.done).length, total: p.milestones.length);
}
