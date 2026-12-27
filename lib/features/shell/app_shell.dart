import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/alerts.dart';
import 'app_menu.dart';
import 'dock.dart';

import '../../app/tokens.dart';
import '../../ui/widgets.dart';

const _tabs = [
  DockItem('Home', Icons.home_outlined, Icons.home_rounded),
  DockItem('Leads', Icons.person_search_outlined, Icons.person_search),
  DockItem('Customers', Icons.groups_outlined, Icons.groups),
  DockItem('Work', Icons.folder_open_outlined, Icons.folder_open),
  DockItem('Billing', Icons.receipt_long_outlined, Icons.receipt_long),
];

/// The main screens that carry a title bar, and what it says. Home draws its own header.
const _titles = {
  '/leads': 'Leads',
  '/customers': 'Customers',
  '/work': 'Work',
  '/billing': 'Billing',
};

/// Phones get a floating dock; wide screens get a side list.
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
            Expanded(
              child: _TabFade(index: shell.currentIndex, child: shell),
            ),
          ],
        ),
      );
    }
    // Only the five main screens carry the menu bar. Pages opened from them have their own header.
    final title = _titles[GoRouterState.of(context).uri.path];
    return Scaffold(
      // Content runs on behind the dock instead of stopping at a hard edge above it.
      extendBody: true,
      appBar: title == null
          ? null
          : AppBar(
              toolbarHeight: 60,
              titleSpacing: Gap.xs,
              leadingWidth: 64,
              leading: Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Menu',
                  constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => openAppMenu(context),
                ),
              ),
              title: Text(title, style: Type.title),
              actions: [
                IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search_rounded, size: 26),
                  onPressed: () => context.push('/search'),
                ),
                const SizedBox(width: Gap.sm),
              ],
            ),
      body: _TabFade(index: shell.currentIndex, child: shell),
      bottomNavigationBar: Center(
        heightFactor: 1,
        child: Dock(items: _tabs, current: shell.currentIndex, onSelect: _open),
      ),
    );
  }
}

/// Fades the new tab in when the tab changes, so switching feels soft without making anyone wait.
class _TabFade extends StatefulWidget {
  const _TabFade({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<_TabFade> with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(vsync: this, duration: Motion.normal, value: 1);

  @override
  void didUpdateWidget(_TabFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !Motion.reduced(context)) _fade.forward(from: 0.25);
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _fade, child: widget.child);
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
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => onSelect(i),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 11),
                      decoration: BoxDecoration(
                        color: i == current ? Palette.lime : Colors.transparent,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          Icon(i == current ? _tabs[i].activeIcon : _tabs[i].icon, size: 22),
                          const SizedBox(width: Gap.sm + 4),
                          Text(
                            _tabs[i].label,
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
