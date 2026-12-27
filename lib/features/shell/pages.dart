import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../ui/format.dart';
import 'menu_entries.dart';
import '../../ui/widgets.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberProvider);
    final business = ref.watch(businessProvider);
    final entries = menuEntriesFor(me.role);
    return Scaffold(
      appBar: AppBar(leading: backOrHome(context), title: const Text('More')),
      body: PageScroll(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RuledRow(
              leading: Avatar(initials(me.name), size: 44),
              title: me.name,
              subtitle: '${me.role.label} · ${business.name}',
              onTap: () => context.push('/profile'),
            ),
            const SizedBox(height: Gap.xs),
            for (final group in MenuGroup.values)
              if (entries.any((e) => e.group == group)) ...[
                SectionHeader(group.label),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                  child: Column(
                    children: [
                      for (final e in entries.where((e) => e.group == group)) _MenuLine(e),
                    ],
                  ),
                ),
              ],
            const SizedBox(height: Gap.lg),
            OutlinedButton(
              onPressed: ref.read(sessionProvider.notifier).signOut,
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuLine extends StatelessWidget {
  const _MenuLine(this.entry);
  final MenuEntry entry;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => context.push(entry.route),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 13),
      child: Row(
        children: [
          Icon(entry.icon, size: 22, color: Palette.graphite),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Text(entry.label, style: Type.body.copyWith(fontWeight: FontWeight.w500)),
          ),
          const Icon(Icons.chevron_right_rounded, color: Palette.mute),
        ],
      ),
    ),
  );
}
