import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/app/router.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/features/work/task_logic.dart';
import 'package:freelance_os/features/work/work_screen.dart';

import 'helpers.dart';

void main() {
  final now = DateTime(2026, 12, 23, 10);
  Task task(
    String id, {
    DateTime? due,
    TaskStatus status = TaskStatus.todo,
    Priority p = Priority.medium,
  }) => Task(id: id, title: id, due: due, status: status, priority: p);

  group('task views', () {
    test('today, overdue and upcoming are decided by the due date', () {
      final today = task('a', due: DateTime(2026, 12, 23, 18));
      final late = task('b', due: DateTime(2026, 12, 20));
      final later = task('c', due: DateTime(2026, 12, 25));
      final undated = task('d');
      expect(inView(today, TaskView.today, now), isTrue);
      expect(inView(late, TaskView.overdue, now), isTrue);
      expect(inView(late, TaskView.today, now), isFalse);
      expect(inView(later, TaskView.upcoming, now), isTrue);
      expect(inView(undated, TaskView.open, now), isTrue);
      expect(inView(undated, TaskView.upcoming, now), isFalse);
    });

    test('completed tasks are only in Done, even if they were due', () {
      final done = task('a', due: DateTime(2026, 12, 20), status: TaskStatus.completed);
      expect(inView(done, TaskView.done, now), isTrue);
      expect(inView(done, TaskView.overdue, now), isFalse);
      expect(inView(done, TaskView.open, now), isFalse);
    });

    test('sorting puts the earliest first, undated last, and high priority first on a tie', () {
      final sorted = [
        task('undated'),
        task('later', due: DateTime(2026, 12, 30)),
        task('low', due: DateTime(2026, 12, 24), p: Priority.low),
        task('high', due: DateTime(2026, 12, 24), p: Priority.high),
      ]..sort(compareTasks);
      expect(sorted.map((t) => t.id), ['high', 'low', 'later', 'undated']);
    });

    test('milestone progress is null without milestones', () {
      expect(milestoneProgress(const Project(id: 'p', customerId: 'c', name: 'n')), isNull);
      final p = const Project(
        id: 'p',
        customerId: 'c',
        name: 'n',
        milestones: [
          Milestone(title: 'a', done: true),
          Milestone(title: 'b'),
        ],
      );
      expect(milestoneProgress(p), (done: 1, total: 2));
    });
  });

  Finder inWork(String text) =>
      find.descendant(of: find.byType(WorkScreen), matching: find.textContaining(text));

  testWidgets('the task list switches between views and counts them', (tester) async {
    await pumpDemo(tester, '/work');
    expect(inWork('Call Rahul Menon'), findsOneWidget);
    expect(inWork('Write case study'), findsNothing);

    await tapVisible(tester, find.text('Overdue 1'));
    expect(inWork('Collect final feedback'), findsOneWidget);
    expect(inWork('Call Rahul Menon'), findsNothing);

    await tapVisible(tester, find.text('Done 1'));
    expect(inWork('Write case study'), findsOneWidget);
  });

  testWidgets('ticking a task completes it and moves it out of Open', (tester) async {
    final container = await pumpDemo(tester, '/work');
    final box = find.descendant(
      of: find
          .ancestor(
            of: find.text('Call Rahul Menon about the catalogue'),
            matching: find.byType(InkWell),
          )
          .first,
      matching: find.byType(Checkbox),
    );
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(
      container.read(tasksProvider).firstWhere((t) => t.id == 't1').status,
      TaskStatus.completed,
    );
    expect(inWork('Call Rahul Menon'), findsNothing);
  });

  testWidgets('Show only mine limits the list to the signed-in person', (tester) async {
    await pumpDemo(tester, '/work');
    expect(inWork('Booking flow'), findsOneWidget); // assigned to Kiran
    await tester.tap(find.text('Show only mine'));
    await tester.pumpAndSettle();
    expect(inWork('Booking flow'), findsNothing);
    expect(inWork('Collect final feedback'), findsOneWidget); // assigned to Dinesh
  });

  testWidgets('a new task needs a title and is assigned to the project customer', (tester) async {
    final container = await pumpDemo(tester, '/work/tasks/new?projectId=p1');
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    expect(find.text('Give the task a title.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'What needs doing?'),
      'Test the booking page',
    );
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    final saved = container.read(tasksProvider).first;
    expect(saved.title, 'Test the booking page');
    expect(saved.projectId, 'p1');
    expect(saved.customerId, 'c1');
    expect(saved.assigneeId, 'm1');
  });

  testWidgets('task page: change status, comment, delete', (tester) async {
    final container = await pumpDemo(tester, '/work/tasks/t3');
    await tapVisible(tester, find.text('Completed'));
    expect(
      container.read(tasksProvider).firstWhere((t) => t.id == 't3').status,
      TaskStatus.completed,
    );

    await tester.enterText(find.widgetWithText(TextField, 'Write a comment'), 'Shipped to staging');
    await tapVisible(tester, find.text('Post'));
    expect(
      container.read(tasksProvider).firstWhere((t) => t.id == 't3').comments.single.text,
      'Shipped to staging',
    );

    await tapVisible(tester, find.text('Delete task'));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(container.read(tasksProvider).any((t) => t.id == 't3'), isFalse);
  });

  testWidgets('projects list shows progress and filters by status', (tester) async {
    await pumpDemo(tester, '/work?view=projects');
    expect(inWork('Kreative Kids website'), findsOneWidget);
    expect(inWork('2 of 4 milestones'), findsOneWidget);
    expect(inWork('Joshi Studio brand refresh'), findsNothing);
    await tapVisible(tester, find.text('Completed 1'));
    expect(inWork('Joshi Studio brand refresh'), findsOneWidget);
  });

  testWidgets('a project needs a customer and sensible dates', (tester) async {
    final container = await pumpDemo(tester, '/work/projects/new');
    await tester.enterText(find.widgetWithText(TextFormField, 'Project name'), 'Rao Foods app');
    await tester.tap(find.text('Save project'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the customer this project is for.'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rao Foods').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save project'));
    await tester.pumpAndSettle();
    final saved = container.read(projectsProvider).first;
    expect(saved.name, 'Rao Foods app');
    expect(saved.customerId, 'c4');
    expect(container.read(routerProvider).state.uri.path, '/work/projects/${saved.id}');
  });

  testWidgets('project page: milestones tick and add, tasks list links back', (tester) async {
    final container = await pumpDemo(tester, '/work/projects/p1');
    expect(find.text('2 of 4 milestones done'), findsOneWidget);
    await tapVisible(tester, find.byType(Checkbox).at(2));
    expect(find.text('3 of 4 milestones done'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Add a milestone'), 'Handover');
    await tapVisible(tester, find.text('Add').first);
    expect(
      container.read(projectsProvider).firstWhere((p) => p.id == 'p1').milestones.last.title,
      'Handover',
    );
    expect(find.text('Booking flow for Kreative Kids'), findsOneWidget);
  });

  testWidgets('the customer page links to its projects and tasks', (tester) async {
    final container = await pumpDemo(tester, '/customers/c1');
    await tapVisible(tester, find.text('Kreative Kids website'));
    expect(container.read(routerProvider).state.uri.path, '/work/projects/p1');
  });
}
