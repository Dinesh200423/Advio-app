import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/lookup.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';
import 'task_logic.dart';

class WorkScreen extends ConsumerStatefulWidget {
  const WorkScreen({super.key, this.showProjects = false});
  final bool showProjects;
  @override
  ConsumerState<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends ConsumerState<WorkScreen> {
  late bool _projects = widget.showProjects;
  TaskView _view = TaskView.open;
  bool _mine = false;
  ProjectStatus? _status = ProjectStatus.active;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xl),
        child: Frame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: Gap.sm),
              Row(
                children: [
                  const Expanded(child: Text('Work', style: Type.title)),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                    ),
                    onPressed: () =>
                        context.push(_projects ? '/work/projects/new' : '/work/tasks/new'),
                    child: Text(_projects ? 'Add project' : 'Add task'),
                  ),
                ],
              ),
              const SizedBox(height: Gap.md),
              FilterChips<bool>(
                options: const [(false, 'Tasks'), (true, 'Projects')],
                selected: _projects,
                onSelected: (v) => setState(() => _projects = v),
              ),
              const SizedBox(height: Gap.md),
              if (_projects) ..._projectList(context) else ..._taskList(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _taskList(BuildContext context) {
    final all = ref.watch(visibleTasksProvider);
    final members = ref.watch(membersProvider);
    final customers = ref.watch(customersProvider);
    final projects = ref.watch(projectsProvider);
    final me = ref.watch(currentMemberProvider);
    final now = ref.watch(nowProvider);

    final scoped = all.where((t) => !_mine || t.assigneeId == me.id).toList();
    final visible = scoped.where((t) => inView(t, _view, now)).toList()..sort(compareTasks);
    final overdue = scoped.where((t) => inView(t, TaskView.overdue, now)).length;

    return [
      FilterChips<TaskView>(
        options: [for (final v in TaskView.values) (v, v.label)],
        selected: _view,
        countOf: (v) => scoped.where((t) => inView(t, v, now)).length,
        onSelected: (v) => setState(() => _view = v),
      ),
      const SizedBox(height: Gap.sm),
      // A wrap, so large text puts the button on its own line instead of overflowing.
      SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              overdue > 0 ? '${plural(overdue, 'task')} overdue' : 'Nothing overdue',
              style: Type.small.copyWith(color: overdue > 0 ? Palette.clay : Palette.graphite),
            ),
            TextButton(
              onPressed: () => setState(() => _mine = !_mine),
              child: Text(_mine ? 'Showing my tasks' : 'Show only mine'),
            ),
          ],
        ),
      ),
      if (visible.isEmpty)
        all.isEmpty
            ? EmptyNote(
                title: 'No tasks yet',
                body:
                    'Add what needs doing, give it a date, and assign it to someone on your team.',
                action: 'Add your first task',
                onAction: () => context.push('/work/tasks/new'),
              )
            : EmptyNote(title: 'Nothing here', body: _emptyText(_view))
      else
        for (var i = 0; i < visible.length; i++)
          _TaskRow(
            task: visible[i],
            who: members.firstName(visible[i].assigneeId),
            context:
                customers.nameOf(visible[i].customerId) ??
                projects.byId(visible[i].projectId)?.name,
            now: now,
            last: i == visible.length - 1,
          ),
    ];
  }

  List<Widget> _projectList(BuildContext context) {
    final all = ref.watch(projectsProvider);
    final customers = ref.watch(customersProvider);
    final members = ref.watch(membersProvider);
    final visible = all.where((p) => _status == null || p.status == _status).toList();

    return [
      FilterChips<ProjectStatus?>(
        options: [for (final s in ProjectStatus.values) (s, s.label), (null, 'All')],
        selected: _status,
        countOf: (s) => s == null ? all.length : all.where((p) => p.status == s).length,
        onSelected: (v) => setState(() => _status = v),
      ),
      const SizedBox(height: Gap.sm),
      if (visible.isEmpty)
        all.isEmpty
            ? EmptyNote(
                title: 'No projects yet',
                body: 'Start a project for a customer to track its milestones and tasks together.',
                action: 'Add your first project',
                onAction: () => context.push('/work/projects/new'),
              )
            : const EmptyNote(title: 'No projects here', body: 'Try another status.')
      else
        for (var i = 0; i < visible.length; i++)
          _ProjectRow(
            project: visible[i],
            customer: customers.nameOf(visible[i].customerId),
            owner: members.firstName(visible[i].ownerId),
            last: i == visible.length - 1,
          ),
    ];
  }
}

String _emptyText(TaskView v) => switch (v) {
  TaskView.today => 'No tasks are due today.',
  TaskView.overdue => 'Nothing is overdue. Well done.',
  TaskView.upcoming => 'No tasks are scheduled for later.',
  TaskView.done => 'Completed tasks will show here.',
  TaskView.open => 'Every task is done.',
};

class _TaskRow extends ConsumerWidget {
  const _TaskRow({
    required this.task,
    required this.who,
    required this.context,
    required this.now,
    required this.last,
  });
  final Task task;
  final String? who;
  final String? context;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext buildContext, WidgetRef ref) {
    final done = task.status == TaskStatus.completed;
    final late = task.isOverdue(now);
    return RuledRow(
      leading: Checkbox(
        value: done,
        visualDensity: VisualDensity.compact,
        activeColor: Palette.ink,
        onChanged: (v) => ref
            .read(tasksProvider.notifier)
            .setStatus(task.id, v == true ? TaskStatus.completed : TaskStatus.todo),
      ),
      title: task.title,
      subtitle: [?who, ?context].join(' · ').ifBlank(null),
      trailing: task.priority == Priority.high && !done
          ? const StatusLabel('High', color: Palette.clay)
          : null,
      trailingNote: task.due == null ? null : relativeDay(task.due!, now),
      noteColor: late ? Palette.clay : null,
      onTap: () => buildContext.push('/work/tasks/${task.id}'),
      last: last,
    );
  }
}

extension on String {
  String? ifBlank(String? other) => isEmpty ? other : this;
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({
    required this.project,
    required this.customer,
    required this.owner,
    required this.last,
  });
  final Project project;
  final String? customer;
  final String? owner;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final progress = milestoneProgress(project);
    return RuledRow(
      title: project.name,
      subtitle: [?customer, ?owner].join(' · '),
      trailing: StatusLabel(project.status.label, color: projectStatusColor(project.status)),
      trailingNote: progress == null ? null : '${progress.done} of ${progress.total} milestones',
      onTap: () => context.push('/work/projects/${project.id}'),
      last: last,
    );
  }
}
