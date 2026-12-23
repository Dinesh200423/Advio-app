import '../../data/alerts.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/lookup.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show requiredField;

class TaskFormScreen extends ConsumerStatefulWidget {
  const TaskFormScreen({super.key, this.taskId, this.projectId, this.customerId});
  final String? taskId;

  /// Pre-selected when a task is started from a project or a customer.
  final String? projectId;
  final String? customerId;
  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Task? _existing = widget.taskId == null
      ? null
      : ref.read(tasksProvider.notifier).find(widget.taskId!);
  late final _title = TextEditingController(text: _existing?.title);
  late final _description = TextEditingController(text: _existing?.description);
  late Priority _priority = _existing?.priority ?? Priority.medium;
  late DateTime? _due = _existing?.due;
  late String? _assigneeId = _existing?.assigneeId ?? ref.read(currentMemberProvider).id;
  late String? _projectId = _existing?.projectId ?? widget.projectId;
  late String? _customerId =
      _existing?.customerId ??
      widget.customerId ??
      ref.read(projectsProvider.notifier).find(widget.projectId ?? '')?.customerId;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final notifier = ref.read(tasksProvider.notifier);
    final task = Task(
      id: _existing?.id ?? newId(),
      title: _title.text.trim(),
      description: _description.text.trim(),
      status: _existing?.status ?? TaskStatus.todo,
      priority: _priority,
      due: _due,
      assigneeId: _assigneeId,
      projectId: _projectId,
      customerId: _customerId,
      comments: _existing?.comments ?? const [],
    );
    if (_existing == null) {
      notifier.add(task);
    } else {
      notifier.update(task);
    }
    if (_existing == null || _existing.assigneeId != task.assigneeId) {
      ref.read(alertsProvider).taskAssigned(task);
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider).where((m) => m.active).toList();
    final projects = ref.watch(projectsProvider);
    final customers = ref.watch(customersProvider).where((c) => !c.archived || c.id == _customerId);
    final editing = _existing != null;

    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit task' : 'New task')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'What needs doing?'),
                    validator: (v) => requiredField(v, 'Give the task a title.'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _description,
                    minLines: 2,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Details (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  DateField(
                    label: 'Due on',
                    value: _due,
                    onChanged: (d) => setState(() => _due = d),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<Priority>(
                    isExpanded: true,
                    initialValue: _priority,
                    decoration: const InputDecoration(labelText: 'Priority'),
                    items: [
                      for (final p in Priority.values)
                        DropdownMenuItem(value: p, child: Text(p.label)),
                    ],
                    onChanged: (v) => setState(() => _priority = v!),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: members.any((m) => m.id == _assigneeId) ? _assigneeId : null,
                    decoration: const InputDecoration(labelText: 'Assigned to'),
                    items: [
                      for (final m in members) DropdownMenuItem(value: m.id, child: Text(m.name)),
                    ],
                    onChanged: (v) => setState(() => _assigneeId = v),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: projects.any((p) => p.id == _projectId) ? _projectId : null,
                    decoration: const InputDecoration(labelText: 'Project (optional)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('No project')),
                      for (final p in projects) DropdownMenuItem(value: p.id, child: Text(p.name)),
                    ],
                    onChanged: (v) => setState(() {
                      _projectId = v;
                      final project = projects.byId(v);
                      if (project != null) _customerId = project.customerId;
                    }),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: customers.any((c) => c.id == _customerId) ? _customerId : null,
                    decoration: const InputDecoration(labelText: 'Customer (optional)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('No customer')),
                      for (final c in customers)
                        DropdownMenuItem(value: c.id, child: Text(c.displayName)),
                    ],
                    onChanged: (v) => setState(() => _customerId = v),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _save,
                    child: Text(editing ? 'Save changes' : 'Save task'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
