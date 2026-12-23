import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/alerts.dart';
import 'app_drawer.dart';

import '../../app/tokens.dart';
import '../../ui/widgets.dart';

const _tabs = [
  ('Home', Icons.home_outlined, Icons.home_rounded),
  ('Leads', Icons.person_search_outlined, Icons.person_search),
  ('Customers', Icons.groups_outlined, Icons.groups),
  ('Work', Icons.folder_open_outlined, Icons.folder_open),
  ('Billing', Icons.receipt_long_outlined, Icons.receipt_long),
];

/// Phones get a bottom bar; wide screens get a side list. Both are text only.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StatefulNavigationShell get shell => widget.shell;

  @override
  void initState() {
    super.initState();
    // Work out what is due or late as soon as the person is in the app.
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(alertsProvider).syncDueAlerts());
  }

  void _open(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _SideList(current: shell.currentIndex, onSelect: _open),
            const VerticalDivider(),
            Expanded(child: shell),
          ],
        ),
      );
    }
    // Only the five main screens carry the menu bar. Pages opened from them have their own header.
    final path = GoRouterState.of(context).uri.path;
    final onTabRoot = const {'/', '/leads', '/customers', '/work', '/billing'}.contains(path);
    return Scaffold(
      // Home draws its own lime header, so only the other main screens get the bar.
      appBar: !onTabRoot || path == '/'
          ? null
          : AppBar(
              toolbarHeight: 56,
              titleSpacing: 0,
              leading: Builder(
                builder: (context) => IconButton(
                  tooltip: 'Menu',
                  icon: const Icon(Icons.menu_rounded, size: 28),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
              title: const Wordmark(size: 15),
              actions: [
                IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search_rounded, size: 26),
                  onPressed: () => context.push('/search'),
                ),
              ],
            ),
      drawer: onTabRoot ? const AppDrawer() : null,
      body: shell,
      bottomNavigationBar: _BottomTabs(current: shell.currentIndex, onSelect: _open),
    );
  }
}

/// A dark pill floating above the content, with the active tab in lime.
class _BottomTabs extends StatelessWidget {
  const _BottomTabs({required this.current, required this.onSelect});
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(Gap.md, Gap.xs, Gap.md, Gap.sm),
        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 6),
        decoration: BoxDecoration(
          color: Palette.ink,
          borderRadius: BorderRadius.circular(34),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < _tabs.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == current,
                  label: _tabs[i].$1,
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(26),
                    onTap: () => onSelect(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            i == current ? _tabs[i].$3 : _tabs[i].$2,
                            size: 24,
                            color: i == current ? Palette.lime : Colors.white70,
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _tabs[i].$1,
                              style: Type.small.copyWith(
                                fontSize: 12,
                                color: i == current ? Palette.lime : Colors.white70,
                                fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SideList extends StatelessWidget {
  const _SideList({required this.current, required this.onSelect});
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(Gap.sm, Gap.sm, 0, Gap.lg),
                child: Wordmark(size: 18),
              ),
              for (var i = 0; i < _tabs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onSelect(i),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: Gap.sm + 4, vertical: 10),
                      decoration: BoxDecoration(
                        color: i == current ? Palette.lime : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(i == current ? _tabs[i].$3 : _tabs[i].$2, size: 22),
                          const SizedBox(width: Gap.sm + 4),
                          Text(
                            _tabs[i].$1,
                            style: Type.body.copyWith(
                              fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              TextButton(
                onPressed: () => context.push('/more'),
                child: const Text('Menu and settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
