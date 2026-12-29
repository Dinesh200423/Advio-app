import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/tokens.dart';
import 'format.dart';

/// Keeps content to a readable width on large screens while filling a phone.
class Frame extends StatelessWidget {
  const Frame({super.key, required this.child, this.maxWidth = 640});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// The body of a page: scrolls, keeps clear of the notch, and runs on underneath the floating dock
/// while leaving room for the last line to be scrolled above it.
class PageScroll extends StatelessWidget {
  const PageScroll({super.key, required this.child, this.top = 0, this.onRefresh});
  final Widget child;
  final double top;

  /// Pulling the page down fetches the latest records.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final page = SingleChildScrollView(
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        Gap.page,
        top,
        Gap.page,
        MediaQuery.paddingOf(context).bottom + Gap.lg,
      ),
      child: Frame(child: child),
    );
    return SafeArea(
      bottom: false,
      child: onRefresh == null
          ? page
          : RefreshIndicator(
              onRefresh: onRefresh!,
              color: Palette.lime,
              backgroundColor: Palette.ink,
              child: page,
            ),
    );
  }
}

/// A surface that can be pressed: it gives slightly under the finger and springs back.
class Tappable extends StatefulWidget {
  const Tappable({super.key, required this.child, this.onTap, this.decoration, this.radius});
  final Widget child;
  final VoidCallback? onTap;
  final BoxDecoration? decoration;
  final double? radius;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(widget.radius ?? Decor.radius);
    return AnimatedScale(
      scale: _pressed && !Motion.reduced(context) ? 0.975 : 1,
      duration: Motion.quick,
      curve: Motion.curve,
      child: DecoratedBox(
        decoration: widget.decoration ?? Decor.card(),
        child: Material(
          color: Colors.transparent,
          borderRadius: corners,
          child: InkWell(
            borderRadius: corners,
            onTap: widget.onTap,
            onHighlightChanged: (on) => setState(() => _pressed = on),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Rows of a long list, twenty at a time, so opening a screen stays quick with thousands of records.
/// Give it a key that changes with the search or filter to start from the top again.
class RowList extends StatefulWidget {
  const RowList({super.key, required this.count, required this.builder});
  final int count;
  final Widget Function(int index) builder;

  @override
  State<RowList> createState() => _RowListState();
}

class _RowListState extends State<RowList> {
  static const _page = 20;
  int _shown = _page;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < widget.count && i < _shown; i++) widget.builder(i),
      if (widget.count > _shown)
        Center(
          child: TextButton(
            onPressed: () => setState(() => _shown += _page),
            child: Text('Show more (${widget.count - _shown} left)'),
          ),
        ),
    ],
  );
}

/// Text-only status label. Colour carries the meaning, so it is always paired with the word.
class StatusLabel extends StatelessWidget {
  const StatusLabel(this.text, {super.key, this.color = Palette.graphite});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: Type.micro.copyWith(color: color, fontWeight: FontWeight.w600),
    ),
  );
}

/// For the `leading` of a page opened from the menu. Normally null, so the usual back arrow shows;
/// when the page was opened straight from its address there is nothing to go back to, so the
/// arrow leads home instead.
Widget? backOrHome(BuildContext context) =>
    ModalRoute.canPopOf(context) ?? false ? null : BackButton(onPressed: () => context.go('/'));

/// The top of a main tab: the one number that sums it up, and the button to add to it. The button
/// drops below when both do not fit, as with large text.
class PageSummary extends StatelessWidget {
  const PageSummary({
    super.key,
    this.figure,
    required this.label,
    this.warning,
    required this.action,
    required this.onAction,
  });

  /// Left out while there is nothing to sum up; [label] then says what the tab is for.
  final String? figure;
  final String label;

  /// The part that needs attention, shown in red beside the label.
  final String? warning;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (figure != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(figure!, style: Type.display, maxLines: 1),
          ),
        Text(label, style: Type.small),
        if (warning != null)
          Text(
            warning!,
            style: Type.small.copyWith(color: Palette.clay, fontWeight: FontWeight.w600),
          ),
      ],
    );
    final button = FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
      ),
      onPressed: onAction,
      icon: const Icon(Icons.add_rounded, size: 20),
      label: Text(action),
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          words,
          const SizedBox(height: Gap.sm),
          button,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: words),
        const SizedBox(width: Gap.md),
        button,
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 28, 0, Gap.sm + 4),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: Type.heading),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    ),
  );
}

/// One item in a list, shown as a white card. [last] is kept so existing lists still compile; cards do not need it.
class RuledRow extends StatelessWidget {
  const RuledRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.trailingNote,
    this.noteColor,
    this.onTap,
    this.last = false,
  });
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final String? trailingNote;
  final Color? noteColor;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Tappable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 14),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Type.body.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: Type.small,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null || trailingNote != null) ...[
                const SizedBox(width: Gap.md),
                // With large text the right side may take at most half the row, so the title never disappears.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: width * 0.5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ?trailing,
                      if (trailingNote != null) ...[
                        const SizedBox(height: 2),
                        Text(trailingNote!, style: Type.micro.copyWith(color: noteColor)),
                      ],
                    ],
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

/// A card with a big figure and a plain label under it.
class Figure extends StatelessWidget {
  const Figure(this.value, this.label, {super.key, this.caption, this.captionColor, this.onTap});
  final String value;
  final String label;
  final String? caption;
  final Color? captionColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tappable(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: Type.bigFigure, maxLines: 1),
          ),
          const SizedBox(height: 2),
          Text(label, style: Type.small),
          if (caption != null) ...[
            const SizedBox(height: 6),
            Text(
              caption!,
              style: Type.micro.copyWith(
                color: captionColor ?? Palette.graphite,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Two figure cards side by side with a gap, as tall as the taller one.
class FigurePair extends StatelessWidget {
  const FigurePair(this.left, this.right, {super.key});
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    ),
  );
}

/// A plain white card for grouping content.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(Gap.md)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: Decor.card(),
    // Lets anything pressable inside show its ripple on top of the card.
    child: Material(color: Colors.transparent, child: child),
  );
}

/// Shown where a list has nothing in it yet: says what the space is for and offers the next step.
class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, required this.title, required this.body, this.action, this.onAction});
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.symmetric(vertical: Gap.md),
    padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.lg),
    decoration: Decor.card(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Type.heading),
        const SizedBox(height: Gap.xs),
        Text(body, style: Type.small.copyWith(fontSize: 14)),
        if (action != null) ...[
          const SizedBox(height: Gap.md),
          FilledButton(onPressed: onAction, child: Text(action!)),
        ],
      ],
    ),
  );
}

/// The initials of a person or business beside their row. The same name always gets the same
/// colour, so a list is easier to scan. Null with large text, where the name needs the room.
Widget? rowAvatar(BuildContext context, String name) {
  if (MediaQuery.textScalerOf(context).scale(1) > 1.3) return null;
  const tones = [
    (Palette.limeSoft, Palette.link),
    (Color(0xFFDFE9F3), Palette.slate),
    (Color(0xFFF6EACB), Palette.amber),
    (Color(0xFFDDEEE1), Palette.moss),
  ];
  final (back, front) = tones[name.codeUnits.fold(0, (a, b) => a + b) % tones.length];
  return Avatar(initials(name), size: 42, color: back, textColor: front);
}

class Avatar extends StatelessWidget {
  const Avatar(
    this.initials, {
    super.key,
    this.size = 36,
    this.color = Palette.ink,
    this.textColor = Colors.white,
  });
  final String initials;
  final double size;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Text(
      initials,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        color: textColor,
        letterSpacing: 0,
        fontSize: size * 0.36,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// A white round button for the top of a page, with an optional count of new things.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.badge = 0,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: true,
    excludeSemantics: true,
    child: Tooltip(
      message: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: Palette.surface, shape: BoxShape.circle),
                child: Icon(icon, size: 22, color: Palette.ink),
              ),
              if (badge > 0)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Palette.clay, shape: BoxShape.circle),
                    child: Text(
                      '$badge',
                      style: Type.micro.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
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

/// The ADVIO wordmark.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 20, this.color = Palette.ink});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    'ADVIO',
    style: TextStyle(
      fontFamily: 'KronaOne',
      fontSize: size,
      letterSpacing: size * 0.22,
      height: 1,
      color: color,
    ),
  );
}

/// The details of a record, grouped on one card.
class FactCard extends StatelessWidget {
  const FactCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
    child: Column(children: children),
  );
}

/// A label on the left and its value on the right, ruled underneath. Used for the details of a record.
class FactRow extends StatelessWidget {
  const FactRow(this.label, this.value, {super.key, this.last = false});
  final String label;
  final Widget value;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      border: last ? null : const Border(bottom: BorderSide(color: Palette.line)),
    ),
    child: Row(
      children: [
        SizedBox(width: 110, child: Text(label, style: Type.small)),
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: value),
        ),
      ],
    ),
  );
}
