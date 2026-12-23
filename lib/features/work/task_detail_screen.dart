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

class TaskDetailScreen extends ConsumerStatefulWidget {
  const TaskDetailScreen({super.key, required this.taskId});
  final String taskId;
  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _addComment() {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    ref
        .read(tasksProvider.notifier)
        .comment(widget.taskId, text, ref.read(currentMemberProvider).id);
    _comment.clear();
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this task?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    ref.read(tasksProvider.notifier).remove(widget.taskId);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.taskId;
    final task = ref.watch(tasksProvider.select((l) => l.where((t) => t.id == id).firstOrNull));
    if (task == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(Gap.lg),
          child: EmptyNote(title: 'Task not found', body: 'It may have been deleted.'),
        ),
      );
    }
    final now = ref.watch(nowProvider);
    final members = ref.watch(membersProvider);
    final customers = ref.watch(customersProvider);
    final projects = ref.watch(projectsProvider);
    final project = projects.byId(task.projectId);
    final late = task.isOverdue(now);

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => context.push('/work/tasks/$id/edit'),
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
                Text(task.title, style: Type.title),
                const SizedBox(height: Gap.sm),
                Wrap(
                  spacing: Gap.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusLabel(task.status.label, color: taskStatusColor(task.status)),
                    Text('${task.priority.label} priority', style: Type.small),
                    if (late) const StatusLabel('Overdue', color: Palette.clay),
                  ],
                ),
                const SectionHeader('Status'),
                FilterChips<TaskStatus>(
                  options: [for (final s in TaskStatus.values) (s, s.label)],
                  selected: task.status,
                  onSelected: (s) => ref.read(tasksProvider.notifier).setStatus(id, s),
                ),
                const SectionHeader('Details'),
                FactRow('Assigned to', Text(members.byId(task.assigneeId)?.name ?? 'Nobody')),
                FactRow(
                  'Due',
                  Text(
                    task.due == null ? 'No date' : shortDate(task.due!, now),
                    style: Type.body.copyWith(color: late ? Palette.clay : Palette.ink),
                  ),
                ),
                if (project != null)
                  FactRow(
                    'Project',
                    InkWell(
                      onTap: () => context.push('/work/projects/${project.id}'),
                      child: Text(
                        project.name,
                        style: Type.body.copyWith(decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                if (customers.byId(task.customerId) != null)
                  FactRow(
                    'Customer',
                    InkWell(
                      onTap: () => context.push('/customers/${task.customerId}'),
                      child: Text(
                        customers.nameOf(task.customerId)!,
                        style: Type.body.copyWith(decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                if (task.description.isNotEmpty) ...[
                  const SectionHeader('Details'),
                  Text(task.description, style: Type.body),
                ],
                const SectionHeader('Comments'),
                TextField(
                  controller: _comment,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Write a comment',
                    suffixIcon: TextButton(onPressed: _addComment, child: const Text('Post')),
                  ),
                  onSubmitted: (_) => _addComment(),
                ),
                const SizedBox(height: Gap.sm),
                if (task.comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: Gap.md),
                    child: Text('No comments yet.', style: Type.small),
                  )
                else
                  for (var i = 0; i < task.comments.length; i++)
                    RuledRow(
                      title: task.comments[i].text,
                      subtitle:
                          '${members.firstName(task.comments[i].byId) ?? 'Someone'} · ${relativeDay(task.comments[i].at, now)}',
                      last: i == task.comments.length - 1,
                    ),
                const SizedBox(height: Gap.lg),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(onPressed: _delete, child: const Text('Delete task')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
