import 'package:material_ui/material_ui.dart';

import '../app/tokens.dart';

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

/// Text-only status label. Colour carries the meaning, so it is always paired with the word.
class StatusLabel extends StatelessWidget {
  const StatusLabel(this.text, {super.key, this.color = Palette.graphite});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: Type.micro.copyWith(color: color, fontWeight: FontWeight.w600),
    ),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, Gap.lg, 0, Gap.sm + 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: Text(title, style: Type.heading)),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ],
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
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: Decor.card(),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 14),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: Gap.sm)],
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
  Widget build(BuildContext context) => Container(
    decoration: Decor.card(),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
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
  Widget build(BuildContext context) =>
      Container(width: double.infinity, padding: padding, decoration: Decor.card(), child: child);
}

/// Shown where a list has nothing in it yet: says what the space is for and offers the next step.
class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, required this.title, required this.body, this.action, this.onAction});
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gap.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Type.heading),
        const SizedBox(height: Gap.xs),
        Text(body, style: Type.small),
        if (action != null) ...[
          const SizedBox(height: Gap.md),
          OutlinedButton(onPressed: onAction, child: Text(action!)),
        ],
      ],
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar(this.initials, {super.key, this.size = 36});
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: Palette.ink, shape: BoxShape.circle),
    child: Text(
      initials,
      style: TextStyle(color: Colors.white, fontSize: size * 0.36, fontWeight: FontWeight.w600),
    ),
  );
}

/// The ADVIO wordmark.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    'ADVIO',
    style: TextStyle(
      fontFamily: 'KronaOne',
      fontSize: size,
      letterSpacing: size * 0.22,
      height: 1,
      color: Palette.ink,
    ),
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
    padding: const EdgeInsets.symmetric(vertical: 10),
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
