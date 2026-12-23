import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/lookup.dart';
import '../../data/session.dart';
import '../../domain/enums.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';
import 'task_logic.dart';

class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key, required this.projectId});
  final String projectId;
  @override
  ConsumerState<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  final _milestone = TextEditingController();

  @override
  void dispose() {
    _milestone.dispose();
    super.dispose();
  }

  void _addMilestone() {
    final text = _milestone.text.trim();
    if (text.isEmpty) return;
    ref.read(projectsProvider.notifier).addMilestone(widget.projectId, text);
    _milestone.clear();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.projectId;
    final project = ref.watch(
      projectsProvider.select((l) => l.where((p) => p.id == id).firstOrNull),
    );
    if (project == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(Gap.lg),
          child: EmptyNote(title: 'Project not found', body: 'It may have been removed.'),
        ),
      );
    }

    final now = ref.watch(nowProvider);
    final members = ref.watch(membersProvider);
    final customers = ref.watch(customersProvider);
    final quotation = ref
        .watch(quotationsProvider)
        .where((q) => q.id == project.quotationId)
        .firstOrNull;
    final tasks = ref.watch(tasksProvider).where((t) => t.projectId == id).toList()
      ..sort((a, b) {
        final doneA = a.status == TaskStatus.completed;
        final doneB = b.status == TaskStatus.completed;
        return doneA == doneB ? compareTasks(a, b) : (doneA ? 1 : -1);
      });
    final progress = milestoneProgress(project);
    final lateEnd =
        project.end != null &&
        project.status != ProjectStatus.completed &&
        project.end!.isBefore(DateTime(now.year, now.month, now.day));

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => context.push('/work/projects/$id/edit'),
            child: const Text('Edit'),
          ),
          const SizedBox(width: Gap.sm),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(project.name, style: Type.title),
                const SizedBox(height: 2),
                InkWell(
                  onTap: () => context.push('/customers/${project.customerId}'),
                  child: Text(
                    customers.nameOf(project.customerId) ?? 'Unknown customer',
                    style: Type.small.copyWith(fontSize: 15, decoration: TextDecoration.underline),
                  ),
                ),
                const SizedBox(height: Gap.sm),
                Wrap(
                  spacing: Gap.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusLabel(project.status.label, color: projectStatusColor(project.status)),
                    if (progress != null)
                      Text(
                        '${progress.done} of ${progress.total} milestones done',
                        style: Type.small,
                      ),
                    if (lateEnd) const StatusLabel('Past its end date', color: Palette.clay),
                  ],
                ),
                const SectionHeader('Status'),
                FilterChips<ProjectStatus>(
                  options: [for (final s in ProjectStatus.values) (s, s.label)],
                  selected: project.status,
                  onSelected: (s) =>
                      ref.read(projectsProvider.notifier).update(project.copyWith(status: s)),
                ),
                const SectionHeader('Details'),
                FactRow('Owner', Text(members.byId(project.ownerId)?.name ?? 'Nobody')),
                FactRow(
                  'Starts',
                  Text(project.start == null ? 'Not set' : shortDate(project.start!, now)),
                ),
                FactRow(
                  'Ends',
                  Text(
                    project.end == null ? 'Not set' : shortDate(project.end!, now),
                    style: Type.body.copyWith(color: lateEnd ? Palette.clay : Palette.ink),
                  ),
                  last: quotation == null,
                ),
                if (quotation != null) FactRow('Quotation', Text(quotation.number), last: true),
                if (project.description.isNotEmpty) ...[
                  const SectionHeader('Description'),
                  Text(project.description, style: Type.body),
                ],
                const SectionHeader('Milestones'),
                if (project.milestones.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: Gap.sm),
                    child: Text(
                      'Break the project into the steps you will report on.',
                      style: Type.small,
                    ),
                  ),
                for (var i = 0; i < project.milestones.length; i++)
                  RuledRow(
                    leading: Checkbox(
                      value: project.milestones[i].done,
                      visualDensity: VisualDensity.compact,
                      activeColor: Palette.ink,
                      onChanged: (_) => ref.read(projectsProvider.notifier).toggleMilestone(id, i),
                    ),
                    title: project.milestones[i].title,
                    trailing: TextButton(
                      onPressed: () => ref.read(projectsProvider.notifier).removeMilestone(id, i),
                      child: const Text('Remove'),
                    ),
                    last: i == project.milestones.length - 1,
                  ),
                const SizedBox(height: Gap.sm),
                TextField(
                  controller: _milestone,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Add a milestone',
                    suffixIcon: TextButton(onPressed: _addMilestone, child: const Text('Add')),
                  ),
                  onSubmitted: (_) => _addMilestone(),
                ),
                SectionHeader(
                  'Tasks',
                  action: 'Add task',
                  onAction: () => context.push('/work/tasks/new?projectId=$id'),
                ),
                if (tasks.isEmpty)
                  const Text('No tasks in this project yet.', style: Type.small)
                else
                  for (var i = 0; i < tasks.length; i++)
                    RuledRow(
                      leading: Checkbox(
                        value: tasks[i].status == TaskStatus.completed,
                        visualDensity: VisualDensity.compact,
                        activeColor: Palette.ink,
                        onChanged: (v) => ref
                            .read(tasksProvider.notifier)
                            .setStatus(
                              tasks[i].id,
                              v == true ? TaskStatus.completed : TaskStatus.todo,
                            ),
                      ),
                      title: tasks[i].title,
                      subtitle: members.firstName(tasks[i].assigneeId),
                      trailingNote: tasks[i].due == null ? null : relativeDay(tasks[i].due!, now),
                      noteColor: tasks[i].isOverdue(now) ? Palette.clay : null,
                      onTap: () => context.push('/work/tasks/${tasks[i].id}'),
                      last: i == tasks.length - 1,
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
