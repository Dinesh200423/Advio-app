import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';

const _pageSize = 20;

class LeadsScreen extends ConsumerStatefulWidget {
  const LeadsScreen({super.key});
  @override
  ConsumerState<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends ConsumerState<LeadsScreen> {
  String _filter = 'all';
  String _query = '';
  int _shown = _pageSize;

  bool _matches(Lead l) {
    if (_filter == 'archived') {
      if (!l.archived) return false;
    } else {
      if (l.archived) return false;
      if (_filter != 'all' && l.stage.name != _filter) return false;
    }
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [l.name, l.company, l.phone, l.email].any((v) => v.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(visibleLeadsProvider);
    final members = ref.watch(membersProvider);
    final business = ref.watch(businessProvider);
    final now = ref.watch(nowProvider);

    final active = all.where((l) => !l.archived).toList();
    final open = active.where((l) => l.stage.isOpen).toList();
    final pipeline = open.fold(0.0, (s, l) => s + l.value);
    final visible = (all.where(_matches).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

    int count(String key) => switch (key) {
      'all' => active.length,
      'archived' => all.where((l) => l.archived).length,
      _ => active.where((l) => l.stage.name == key).length,
    };

    final options = [
      ('all', 'All'),
      for (final s in LeadStage.values) (s.name, s.label),
      if (all.any((l) => l.archived)) ('archived', 'Archived'),
    ];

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
                  Expanded(child: Text('Leads', style: Type.title)),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                    ),
                    onPressed: () => context.push('/leads/new'),
                    child: const Text('Add lead'),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                active.isEmpty
                    ? 'Everyone who asks about your work will appear here.'
                    : '${open.length} open · ${money(pipeline, business.currency)} in the pipeline',
                style: Type.small,
              ),
              const SizedBox(height: Gap.md),
              TextField(
                decoration: const InputDecoration(hintText: 'Search leads'),
                onChanged: (v) => setState(() {
                  _query = v;
                  _shown = _pageSize;
                }),
              ),
              const SizedBox(height: Gap.md),
              FilterChips<String>(
                options: options,
                selected: _filter,
                countOf: (k) => count(k),
                onSelected: (v) => setState(() {
                  _filter = v;
                  _shown = _pageSize;
                }),
              ),
              const SizedBox(height: Gap.sm),
              if (visible.isEmpty)
                active.isEmpty && _filter == 'all' && _query.isEmpty
                    ? EmptyNote(
                        title: 'No leads yet',
                        body: 'Add the first person who has asked about your work, then follow them up from here.',
                        action: 'Add your first lead',
                        onAction: () => context.push('/leads/new'),
                      )
                    : const EmptyNote(
                        title: 'No leads match',
                        body: 'Try a different search or filter.',
                      )
              else ...[
                for (var i = 0; i < visible.length && i < _shown; i++)
                  _LeadRow(
                    lead: visible[i],
                    members: members,
                    currency: business.currency,
                    now: now,
                    last: i == visible.length - 1 || i == _shown - 1,
                  ),
                if (visible.length > _shown)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.sm),
                    child: Center(
                      child: TextButton(
                        onPressed: () => setState(() => _shown += _pageSize),
                        child: Text('Show more (${visible.length - _shown} left)'),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LeadRow extends StatelessWidget {
  const _LeadRow({
    required this.lead,
    required this.members,
    required this.currency,
    required this.now,
    required this.last,
  });
  final Lead lead;
  final List<Member> members;
  final String currency;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    final due = lead.stage.isOpen && lead.followUp != null;
    final late = due && lead.followUp!.isBefore(today);
    final owner = members.where((m) => m.id == lead.ownerId).map((m) => m.firstName).firstOrNull;
    return RuledRow(
      title: lead.displayName,
      subtitle: [lead.stage.label, lead.source.label, ?owner].join(' · '),
      trailing: lead.value > 0 ? Text(money(lead.value, currency), style: Type.figure) : null,
      trailingNote: due ? 'Follow-up ${relativeDay(lead.followUp!, now).toLowerCase()}' : null,
      noteColor: late ? Palette.clay : null,
      onTap: () => context.push('/leads/${lead.id}'),
      last: last,
    );
  }
}
