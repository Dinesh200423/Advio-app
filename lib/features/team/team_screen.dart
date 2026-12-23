import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';

const roleSummary = {
  Role.owner: 'Everything, including the subscription. There is one owner.',
  Role.admin: 'Everything except the subscription. Can add and manage managers and staff.',
  Role.manager: 'Works with all leads, customers, projects and billing, and sees reports.',
  Role.staff: 'Sees only the leads, tasks and projects assigned to them.',
};

class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberProvider);
    final members = ref.watch(membersProvider);
    final demo = ref.watch(sessionProvider.select((s) => s.demo));
    final preview = ref.watch(previewAsProvider);

    if (!me.role.canManageTeam) {
      return Scaffold(
        appBar: AppBar(title: const Text('Team')),
        body: const SafeArea(
          child: Frame(
            child: Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: EmptyNote(
                title: 'Only owners and admins manage the team',
                body: 'Ask your owner or an admin if you need someone added or changed.',
              ),
            ),
          ),
        ),
      );
    }

    final active = members.where((m) => m.active).toList();
    final inactive = members.where((m) => !m.active).toList();

    Widget row(Member m, {bool last = false}) => RuledRow(
      leading: Avatar(initials(m.name)),
      title: m.id == me.id ? '${m.name} (you)' : m.name,
      subtitle: m.email,
      trailing: StatusLabel(m.active ? m.role.label : 'Deactivated'),
      onTap: () => context.push('/team/${m.id}'),
      last: last,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Team'),
        actions: [
          TextButton(onPressed: () => context.push('/team/new'), child: const Text('Add person')),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < active.length; i++)
                  row(active[i], last: i == active.length - 1),
                if (inactive.isNotEmpty) ...[
                  const SectionHeader('Deactivated'),
                  for (var i = 0; i < inactive.length; i++)
                    row(inactive[i], last: i == inactive.length - 1),
                ],
                const SectionHeader('What each role can do'),
                for (final r in Role.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${r.label}. ',
                            style: Type.small.copyWith(
                              color: Palette.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextSpan(text: roleSummary[r], style: Type.small),
                        ],
                      ),
                    ),
                  ),
                if (demo) ...[
                  const SectionHeader('Preview the app as someone else'),
                  Text(
                    'Sample workspace only. See what each role sees without signing out.',
                    style: Type.small,
                  ),
                  const SizedBox(height: Gap.sm),
                  FilterChips<String>(
                    options: [for (final m in active) (m.id, '${m.firstName} · ${m.role.label}')],
                    selected: preview ?? active.first.id,
                    onSelected: (id) =>
                        ref.read(previewAsProvider.notifier).set(id == active.first.id ? null : id),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
