import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show requiredField;

class ProjectFormScreen extends ConsumerStatefulWidget {
  const ProjectFormScreen({super.key, this.projectId, this.customerId});
  final String? projectId;
  final String? customerId;
  @override
  ConsumerState<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends ConsumerState<ProjectFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Project? _existing = widget.projectId == null
      ? null
      : ref.read(projectsProvider.notifier).find(widget.projectId!);
  late final _name = TextEditingController(text: _existing?.name);
  late final _description = TextEditingController(text: _existing?.description);
  late String? _customerId = _existing?.customerId ?? widget.customerId;
  late ProjectStatus _status = _existing?.status ?? ProjectStatus.planned;
  late String? _ownerId = _existing?.ownerId ?? ref.read(currentMemberProvider).id;
  late DateTime? _start = _existing?.start;
  late DateTime? _end = _existing?.end;
  late String? _quotationId = _existing?.quotationId;
  String? _dateError;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    final valid = _form.currentState!.validate();
    final badDates = _start != null && _end != null && _end!.isBefore(_start!);
    setState(() => _dateError = badDates ? 'The end date cannot be before the start date.' : null);
    if (!valid || badDates) return;

    final project = Project(
      id: _existing?.id ?? newId(),
      customerId: _customerId!,
      name: _name.text.trim(),
      status: _status,
      ownerId: _ownerId,
      start: _start,
      end: _end,
      quotationId: _quotationId,
      description: _description.text.trim(),
      milestones: _existing?.milestones ?? const [],
    );
    final notifier = ref.read(projectsProvider.notifier);
    if (_existing == null) {
      notifier.add(project);
      context.pushReplacement('/work/projects/${project.id}');
    } else {
      notifier.update(project);
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider).where((m) => m.active).toList();
    final customers = ref
        .watch(customersProvider)
        .where((c) => !c.archived || c.id == _customerId)
        .toList();
    final now = ref.watch(nowProvider);
    final quotations = ref
        .watch(quotationsProvider)
        .where((q) => q.customerId == _customerId && q.status == QuotationStatus.accepted)
        .toList();
    final editing = _existing != null;

    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit project' : 'New project')),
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
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Project name'),
                    validator: (v) => requiredField(v, 'Give the project a name.'),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: customers.any((c) => c.id == _customerId) ? _customerId : null,
                    decoration: const InputDecoration(labelText: 'Customer'),
                    hint: const Text('Choose a customer'),
                    items: [
                      for (final c in customers)
                        DropdownMenuItem(value: c.id, child: Text(c.displayName)),
                    ],
                    validator: (v) => v == null ? 'Choose the customer this project is for.' : null,
                    onChanged: (v) => setState(() {
                      _customerId = v;
                      _quotationId = null;
                    }),
                  ),
                  if (customers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.xs),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text('You have no customers yet.', style: Type.small),
                          ),
                          TextButton(
                            onPressed: () => context.push('/customers/new'),
                            child: const Text('Add a customer'),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<ProjectStatus>(
                    isExpanded: true,
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      for (final s in ProjectStatus.values)
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) => setState(() => _status = v!),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: members.any((m) => m.id == _ownerId) ? _ownerId : null,
                    decoration: const InputDecoration(labelText: 'Owner'),
                    items: [
                      for (final m in members) DropdownMenuItem(value: m.id, child: Text(m.name)),
                    ],
                    onChanged: (v) => setState(() => _ownerId = v),
                  ),
                  const SizedBox(height: Gap.md),
                  Row(
                    children: [
                      Expanded(
                        child: DateField(
                          label: 'Starts',
                          value: _start,
                          onChanged: (d) => setState(() => _start = d),
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: DateField(
                          label: 'Ends',
                          value: _end,
                          onChanged: (d) => setState(() => _end = d),
                        ),
                      ),
                    ],
                  ),
                  if (_dateError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.xs),
                      child: Text(_dateError!, style: Type.micro.copyWith(color: Palette.clay)),
                    ),
                  if (quotations.isNotEmpty) ...[
                    const SizedBox(height: Gap.md),
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: quotations.any((q) => q.id == _quotationId)
                          ? _quotationId
                          : null,
                      decoration: const InputDecoration(labelText: 'Accepted quotation (optional)'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('None')),
                        for (final q in quotations)
                          DropdownMenuItem(
                            value: q.id,
                            child: Text('${q.number} · ${shortDate(q.date, now)}'),
                          ),
                      ],
                      onChanged: (v) => setState(() => _quotationId = v),
                    ),
                  ],
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _description,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _save,
                    child: Text(editing ? 'Save changes' : 'Save project'),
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
