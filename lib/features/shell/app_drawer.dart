import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'menu_entries.dart';

/// The menu that slides in from the left on phones.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberProvider);
    final business = ref.watch(businessProvider);

    return Drawer(
      backgroundColor: Palette.paper,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/profile');
                },
                child: Container(
                  padding: const EdgeInsets.all(Gap.md),
                  decoration: Decor.card(),
                  child: Row(
                    children: [
                      Avatar(initials(me.name), size: 44),
                      const SizedBox(width: Gap.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              me.name,
                              style: Type.body.copyWith(fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${me.role.label} · ${business.name}',
                              style: Type.small,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Gap.md),
              Expanded(
                child: ListView(
                  children: [
                    for (final e in menuEntriesFor(me.role))
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.pop(context);
                          context.push(e.route);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 4,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: e.color,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: Gap.md),
                              Expanded(
                                child: Text(
                                  e.label,
                                  style: Type.body.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                  ref.read(sessionProvider.notifier).signOut();
                },
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
