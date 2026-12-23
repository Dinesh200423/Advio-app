import '../../data/alerts.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show emailField, requiredField;
import 'duplicates.dart';

class LeadFormScreen extends ConsumerStatefulWidget {
  const LeadFormScreen({super.key, this.leadId});
  final String? leadId;
  @override
  ConsumerState<LeadFormScreen> createState() => _LeadFormScreenState();
}

class _LeadFormScreenState extends ConsumerState<LeadFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Lead? _existing = widget.leadId == null
      ? null
      : ref.read(leadsProvider.notifier).find(widget.leadId!);
  late final _name = TextEditingController(text: _existing?.name);
  late final _company = TextEditingController(text: _existing?.company);
  late final _phone = TextEditingController(text: _existing?.phone);
  late final _email = TextEditingController(text: _existing?.email);
  late final _value = TextEditingController(
    text: _existing == null || _existing.value == 0 ? '' : _existing.value.toStringAsFixed(0),
  );
  late final _notes = TextEditingController(text: _existing?.notes);
  late LeadSource _source = _existing?.source ?? LeadSource.other;
  late String? _ownerId = _existing?.ownerId ?? ref.read(currentMemberProvider).id;
  late DateTime? _followUp = _existing?.followUp;

  @override
  void dispose() {
    for (final c in [_name, _company, _phone, _email, _value, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final leads = ref.read(leadsProvider);
    final duplicates = findDuplicates(
      phone: _phone.text,
      email: _email.text,
      leads: leads,
      customers: ref.read(customersProvider),
      ignoreLeadId: _existing?.id,
    );
    if (duplicates.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('This may already exist'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final d in duplicates)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.xs),
                  child: Text('${d.label} (${d.reason})', style: Type.body),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Go back'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save anyway'),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }

    final value = double.tryParse(_value.text.replaceAll(',', '').trim()) ?? 0;
    final notifier = ref.read(leadsProvider.notifier);
    if (_existing == null) {
      final lead = Lead(
        id: newId(),
        name: _name.text.trim(),
        company: _company.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        source: _source,
        ownerId: _ownerId,
        value: value,
        notes: _notes.text.trim(),
        followUp: _followUp,
        createdAt: ref.read(nowProvider),
      );
      notifier.add(lead);
      ref.read(alertsProvider).leadAssigned(lead);
      context.pushReplacement('/leads/${lead.id}');
    } else {
      final updated = _existing.copyWith(
        name: _name.text.trim(),
        company: _company.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        source: _source,
        ownerId: _ownerId,
        value: value,
        notes: _notes.text.trim(),
        followUp: _followUp,
        clearFollowUp: _followUp == null,
      );
      notifier.update(updated);
      if (updated.ownerId != _existing.ownerId) ref.read(alertsProvider).leadAssigned(updated);
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider).where((m) => m.active).toList();
    final editing = _existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit lead' : 'New lead')),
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
                    decoration: const InputDecoration(labelText: 'Contact name'),
                    validator: (v) => requiredField(v, 'Enter the contact name.'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _company,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Company (optional)'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                    validator: (_) => _phone.text.trim().isEmpty && _email.text.trim().isEmpty
                        ? 'Add a phone number or an email so you can reach them.'
                        : null,
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? null : emailField(v),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<LeadSource>(
                    isExpanded: true,
                    initialValue: _source,
                    decoration: const InputDecoration(labelText: 'Where did they come from?'),
                    items: [
                      for (final s in LeadSource.values)
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) => setState(() => _source = v!),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _value,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Estimated value',
                      prefixText: '${ref.watch(businessProvider).currency} ',
                    ),
                    validator: (v) =>
                        (v == null ||
                            v.trim().isEmpty ||
                            double.tryParse(v.replaceAll(',', '').trim()) != null)
                        ? null
                        : 'Enter a number.',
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
                  DateField(
                    label: 'Follow up on',
                    value: _followUp,
                    onChanged: (d) => setState(() => _followUp = d),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _notes,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Notes', alignLabelWithHint: true),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _save,
                    child: Text(editing ? 'Save changes' : 'Save lead'),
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
