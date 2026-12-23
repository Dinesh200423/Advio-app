import '../../data/alerts.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/backend/backend.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/contact_buttons.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';

class LeadDetailScreen extends ConsumerStatefulWidget {
  const LeadDetailScreen({super.key, required this.leadId});
  final String leadId;
  @override
  ConsumerState<LeadDetailScreen> createState() => _LeadDetailScreenState();
}

class _LeadDetailScreenState extends ConsumerState<LeadDetailScreen> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _addNote() {
    final text = _note.text.trim();
    if (text.isEmpty) return;
    ref
        .read(leadsProvider.notifier)
        .logNote(widget.leadId, text, ref.read(currentMemberProvider).id);
    _note.clear();
  }

  Future<void> _convert(Lead lead) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Convert to customer?'),
        content: Text(
          'This creates a customer record for ${lead.displayName} and marks the lead as won.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Convert'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await ref.read(leadsProvider.notifier).convert(lead, ref.read(currentMemberProvider).id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Converted to customer.')));
      }
    } on BackendFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = ref.watch(
      leadsProvider.select((l) => l.where((x) => x.id == widget.leadId).firstOrNull),
    );
    final members = ref.watch(membersProvider);
    final business = ref.watch(businessProvider);
    final now = ref.watch(nowProvider);
    final notifier = ref.read(leadsProvider.notifier);
    final me = ref.watch(currentMemberProvider);

    if (lead == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(Gap.lg),
          child: EmptyNote(title: 'Lead not found', body: 'It may have been removed.'),
        ),
      );
    }

    final today = DateTime(now.year, now.month, now.day);
    final late = lead.followUp != null && lead.stage.isOpen && lead.followUp!.isBefore(today);
    String who(String id) =>
        members.where((m) => m.id == id).map((m) => m.firstName).firstOrNull ?? 'Someone';

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => context.push('/leads/${lead.id}/edit'),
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
                Text(lead.name, style: Type.title),
                if (lead.company.isNotEmpty)
                  Text(lead.company, style: Type.small.copyWith(fontSize: 15)),
                const SizedBox(height: Gap.sm),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusLabel(lead.stage.label, color: leadStageColor(lead.stage)),
                    Text(lead.source.label, style: Type.small),
                    if (lead.archived) const StatusLabel('Archived'),
                  ],
                ),
                const SizedBox(height: Gap.md),
                Row(
                  children: [
                    Expanded(
                      child: Figure(
                        lead.value > 0 ? money(lead.value, business.currency) : 'Not set',
                        'Estimated value',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Figure(
                        lead.followUp == null ? 'None' : relativeDay(lead.followUp!, now),
                        late ? 'Follow-up overdue' : 'Follow-up',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.sm),
                ContactButtons(phone: lead.phone, email: lead.email),
                const SectionHeader('Stage'),
                FilterChips<LeadStage>(
                  options: [for (final s in LeadStage.values) (s, s.label)],
                  selected: lead.stage,
                  onSelected: (s) => notifier.moveTo(lead.id, s, me.id),
                ),
                const SectionHeader('Details'),
                FactRow(
                  'Owner',
                  DropdownButton<String>(
                    value: members.any((m) => m.id == lead.ownerId) ? lead.ownerId : null,
                    hint: const Text('Unassigned'),
                    underline: const SizedBox.shrink(),
                    isDense: true,
                    isExpanded: true,
                    items: [
                      for (final m in members.where((m) => m.active))
                        DropdownMenuItem(value: m.id, child: Text(m.name)),
                    ],
                    onChanged: (v) {
                      final updated = lead.copyWith(ownerId: v);
                      notifier.update(updated);
                      notifier.logNote(lead.id, 'Assigned to ${who(v!)}', me.id);
                      ref.read(alertsProvider).leadAssigned(updated);
                    },
                  ),
                ),
                FactRow(
                  'Follow up on',
                  SizedBox(
                    width: 200,
                    child: DateField(
                      label: 'Follow-up date',
                      value: lead.followUp,
                      onChanged: (d) => notifier.update(
                        d == null ? lead.copyWith(clearFollowUp: true) : lead.copyWith(followUp: d),
                      ),
                    ),
                  ),
                ),
                FactRow(
                  'Phone',
                  Text(lead.phone.isEmpty ? 'Not added' : lead.phone, style: Type.body),
                ),
                FactRow(
                  'Email',
                  Text(lead.email.isEmpty ? 'Not added' : lead.email, style: Type.body),
                ),
                FactRow(
                  'Added',
                  Text(shortDate(lead.createdAt, now), style: Type.body),
                  last: true,
                ),
                if (lead.notes.isNotEmpty) ...[
                  const SectionHeader('Notes'),
                  Text(lead.notes, style: Type.body),
                ],
                const SectionHeader('History'),
                TextField(
                  controller: _note,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Log a call, message or meeting',
                    suffixIcon: TextButton(onPressed: _addNote, child: const Text('Add')),
                  ),
                  onSubmitted: (_) => _addNote(),
                ),
                const SizedBox(height: Gap.sm),
                if (lead.history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: Gap.md),
                    child: Text('Nothing logged yet.', style: Type.small),
                  )
                else
                  for (var i = 0; i < lead.history.length; i++)
                    RuledRow(
                      title: lead.history[i].text,
                      subtitle:
                          '${who(lead.history[i].byId)} · ${relativeDay(lead.history[i].at, now)}',
                      last: i == lead.history.length - 1,
                    ),
                const SizedBox(height: Gap.lg),
                if (lead.customerId != null)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'This lead is now a customer.',
                          style: Type.small.copyWith(
                            color: Palette.moss,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push('/customers/${lead.customerId}'),
                        child: const Text('View customer'),
                      ),
                    ],
                  )
                else if (!lead.archived && lead.stage != LeadStage.lost)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => _convert(lead),
                      child: const Text('Convert to customer'),
                    ),
                  ),
                const SizedBox(height: Gap.sm),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      notifier.update(lead.copyWith(archived: !lead.archived));
                      if (!lead.archived) {
                        context.pop();
                      }
                    },
                    child: Text(lead.archived ? 'Restore lead' : 'Archive lead'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
