import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'menu_entries.dart';

/// Drops the menu down from the hamburger button.
Future<void> openAppMenu(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(_MenuRoute(still: Motion.reduced(context)));

class _MenuRoute extends PopupRoute<void> {
  _MenuRoute({required this.still});

  /// Opens and closes without movement, for people who asked for less of it.
  final bool still;

  @override
  Color? get barrierColor => const Color(0x73111311);
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Close menu';
  @override
  Duration get transitionDuration => still ? Duration.zero : const Duration(milliseconds: 520);
  @override
  Duration get reverseTransitionDuration =>
      still ? Duration.zero : const Duration(milliseconds: 220);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> _) =>
      AppMenu(animation: animation);
}

/// The menu itself: a dark panel that unrolls, with its rows dropping in one after another.
class AppMenu extends ConsumerWidget {
  const AppMenu({super.key, required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberProvider);
    final business = ref.watch(businessProvider);
    final entries = menuEntriesFor(me.role);
    final router = GoRouter.of(context);

    void open(String route) {
      Navigator.pop(context);
      router.push(route);
    }

    final rows = <Widget>[
      for (var i = 0; i < entries.length; i++) ...[
        if (i > 0 && entries[i].group != entries[i - 1].group)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Divider(color: Color(0x24FFFFFF)),
          ),
        _MenuRow(
          icon: entries[i].icon,
          label: entries[i].label,
          onTap: () => open(entries[i].route),
        ),
      ],
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Divider(color: Color(0x24FFFFFF)),
      ),
      _MenuRow(
        icon: Icons.logout_rounded,
        label: 'Sign out',
        onTap: () {
          Navigator.pop(context);
          ref.read(sessionProvider.notifier).signOut();
        },
      ),
    ];

    return SafeArea(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.xs, Gap.sm, Gap.sm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 312),
            child: ClipRRect(
              clipper: _Unroll(
                CurvedAnimation(
                  parent: animation,
                  curve: const Interval(0, 0.62, curve: Curves.easeOutCubic),
                  reverseCurve: Curves.easeInCubic,
                ),
              ),
              child: Material(
                color: Palette.ink,
                child: Padding(
                  padding: const EdgeInsets.all(Gap.sm),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          // Sits exactly over the hamburger, and turns from it into a cross.
                          IconButton(
                            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                            icon: AnimatedIcon(
                              icon: AnimatedIcons.menu_close,
                              semanticLabel: 'Close menu',
                              progress: animation,
                              color: Palette.lime,
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                          const SizedBox(width: Gap.xs),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  me.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Type.body.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                  ),
                                ),
                                Text(
                                  '${me.role.label} · ${business.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Type.micro.copyWith(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                          Avatar(
                            initials(me.name),
                            size: 38,
                            color: Palette.lime,
                            textColor: Palette.ink,
                          ),
                          const SizedBox(width: Gap.xs),
                        ],
                      ),
                      const SizedBox(height: Gap.sm),
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              for (var i = 0; i < rows.length; i++)
                                _Cascade(
                                  animation: animation,
                                  index: i,
                                  count: rows.length,
                                  child: rows[i],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uncovers the panel from the top down. Only the clip moves, so the rows are laid out once.
class _Unroll extends CustomClipper<RRect> {
  _Unroll(this.open) : super(reclip: open);
  final Animation<double> open;

  @override
  RRect getClip(Size size) {
    const closed = 64.0;
    final height = closed + (math.max(size.height, closed) - closed) * open.value;
    return RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, height),
      const Radius.circular(28),
    );
  }

  @override
  bool shouldReclip(_Unroll old) => old.open != open;
}

/// Swings one row down into place from its top edge, a beat after the row above it.
class _Cascade extends StatelessWidget {
  const _Cascade({
    required this.animation,
    required this.index,
    required this.count,
    required this.child,
  });
  final Animation<double> animation;
  final int index;
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const swing = 0.42;
    final start = 0.1 + (1 - swing - 0.1) * index / count;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(
          ((animation.value - start) / swing).clamp(0.0, 1.0),
        );
        if (t == 1) return child!;
        return Opacity(
          opacity: t,
          child: Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..translateByDouble(0, -18 * (1 - t), 0, 1)
              ..rotateX(-1.1 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 22, color: Colors.white70),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Text(
              label,
              style: Type.body.copyWith(color: Colors.white, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    ),
  );
}
