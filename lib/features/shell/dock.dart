import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';

class DockItem {
  const DockItem(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// How strongly an icon is magnified: 1 right under the finger, easing to 0 at [_reach] slots away.
double dockMagnification(double slotsAway) {
  const reach = 1.9;
  if (slotsAway >= reach) return 0;
  return (math.cos(slotsAway / reach * math.pi) + 1) / 2;
}

/// The dark pill that floats above the content. Icons swell and rise under a finger or mouse, and
/// their neighbours make room. Tap an icon, or slide along the dock and let go on one.
///
/// Only transforms change while it moves: nothing is laid out again, so it keeps up with the finger.
class Dock extends StatefulWidget {
  const Dock({super.key, required this.items, required this.current, required this.onSelect});
  final List<DockItem> items;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  State<Dock> createState() => _DockState();
}

class _DockState extends State<Dock> with SingleTickerProviderStateMixin {
  late final _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
    reverseDuration: const Duration(milliseconds: 320),
  );
  late final _swell = CurvedAnimation(
    parent: _lift,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeInOutCubic,
  );
  final _x = ValueNotifier<double>(0);
  bool _held = false;
  int? _sliding;

  @override
  void dispose() {
    _swell.dispose();
    _lift.dispose();
    _x.dispose();
    super.dispose();
  }

  void _raise(double x) {
    _x.value = x;
    _held = true;
    if (!Motion.reduced(context)) _lift.forward();
  }

  /// Finishes growing before settling, so even a quick tap is felt.
  void _settle() {
    _held = false;
    if (_lift.value == 0 && !_lift.isAnimating) return;
    _lift.forward().whenComplete(() {
      if (mounted && !_held) _lift.reverse();
    });
  }

  int _indexAt(double x, double slot) => (x / slot).floor().clamp(0, widget.items.length - 1);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: RepaintBoundary(
        child: Container(
          margin: const EdgeInsets.fromLTRB(Gap.md, Gap.lg, Gap.md, 10),
          padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
          constraints: const BoxConstraints(maxWidth: 520),
          decoration: BoxDecoration(
            color: Palette.ink,
            borderRadius: BorderRadius.circular(34),
            boxShadow: const [
              BoxShadow(color: Color(0x40191B17), blurRadius: 20, offset: Offset(0, 8)),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final slot = box.maxWidth / widget.items.length;
              return MouseRegion(
                onEnter: (e) => _raise(e.localPosition.dx),
                onHover: (e) => _x.value = e.localPosition.dx,
                onExit: (_) => _settle(),
                child: Listener(
                  onPointerDown: (e) => _raise(e.localPosition.dx),
                  onPointerMove: (e) => _x.value = e.localPosition.dx,
                  onPointerUp: (e) {
                    if (e.kind != PointerDeviceKind.mouse) _settle();
                  },
                  onPointerCancel: (_) => _settle(),
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) {
                      final i = _indexAt(d.localPosition.dx, slot);
                      if (i != _sliding) HapticFeedback.selectionClick();
                      _sliding = i;
                    },
                    onHorizontalDragEnd: (_) {
                      final i = _sliding;
                      _sliding = null;
                      if (i != null) widget.onSelect(i);
                    },
                    onHorizontalDragCancel: () => _sliding = null,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_swell, _x]),
                      builder: (context, _) => _row(slot),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _row(double slot) {
    final n = widget.items.length;
    final m = [
      for (var i = 0; i < n; i++)
        dockMagnification((_x.value - (i + 0.5) * slot).abs() / slot) * _swell.value,
    ];
    // Bigger icons take a wider share of the dock, which pushes their neighbours aside.
    final widths = [for (final v in m) 1 + 0.32 * v];
    final unit = slot * n / widths.fold(0.0, (a, b) => a + b);
    var left = 0.0;
    final children = <Widget>[];
    for (var i = 0; i < n; i++) {
      final w = widths[i] * unit;
      children.add(
        Expanded(
          child: Transform.translate(
            offset: Offset(left + w / 2 - (i + 0.5) * slot, 0),
            child: _DockButton(
              item: widget.items[i],
              active: i == widget.current,
              magnified: m[i],
              onTap: () => widget.onSelect(i),
            ),
          ),
        ),
      );
      left += w;
    }
    return Row(children: children);
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.item,
    required this.active,
    required this.magnified,
    required this.onTap,
  });
  final DockItem item;
  final bool active;
  final double magnified;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: active,
    label: item.label,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 9, 0, 9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(0, -12 * magnified),
                child: Transform.scale(
                  scale: 1 + 0.45 * magnified,
                  alignment: Alignment.bottomCenter,
                  child: AnimatedContainer(
                    duration: Motion.normal,
                    curve: Motion.curve,
                    width: active ? 50 : 34,
                    height: 32,
                    decoration: BoxDecoration(
                      // Solid when raised, so the icon still reads once it leaves the dock.
                      color: active
                          ? Palette.lime
                          : Color.lerp(Palette.ink, const Color(0xFF3A3E35), magnified),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      active ? item.activeIcon : item.icon,
                      size: 22,
                      color: active ? Palette.ink : Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  style: Type.micro.copyWith(
                    fontSize: 11.5,
                    color: active ? Palette.lime : Colors.white.withValues(alpha: 0.78),
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
