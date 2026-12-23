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
      appBar: AppBar(title: const Text('More')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
          child: Frame(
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
                for (var i = 0; i < entries.length; i += 2)
                  FigurePair(
                    _MenuTile(entries[i]),
                    i + 1 < entries.length ? _MenuTile(entries[i + 1]) : const SizedBox.shrink(),
                  ),
                const SizedBox(height: Gap.sm),
                OutlinedButton(
                  onPressed: ref.read(sessionProvider.notifier).signOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile(this.entry);
  final MenuEntry entry;

  @override
  Widget build(BuildContext context) => Container(
    decoration: Decor.card(),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push(entry.route),
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 22,
                height: 3,
                decoration: BoxDecoration(
                  color: entry.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: Gap.md),
              Text(entry.label, style: Type.body.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    ),
  );
}
