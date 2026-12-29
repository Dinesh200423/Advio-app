import 'package:material_ui/material_ui.dart';

import '../app/tokens.dart';
import 'format.dart';

/// A row of text filters. The chosen one is filled with ink, the others are plain.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.countOf,
  });
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final int Function(T value)? countOf;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      // The row runs to the edge of the screen, which shows there is more to scroll to.
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final (value, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: Gap.sm),
              child: Semantics(
                button: true,
                selected: value == selected,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onSelected(value),
                  child: AnimatedContainer(
                    duration: Motion.quick,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: value == selected ? Palette.ink : Palette.surface,
                      border: Border.all(color: value == selected ? Palette.ink : Palette.surface),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      countOf == null ? label : '$label ${countOf!(value)}',
                      style: Type.small.copyWith(
                        color: value == selected ? Colors.white : Palette.graphite,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Switches between the two or three halves of a screen. The marker slides to the chosen one.
class SegmentSwitch<T> extends StatelessWidget {
  const SegmentSwitch({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final index = options.indexWhere((o) => o.$1 == selected);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Palette.well, borderRadius: BorderRadius.circular(28)),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: Motion.reduced(context) ? Duration.zero : Motion.normal,
              curve: Motion.curve,
              alignment: Alignment(-1 + 2 * index / (options.length - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Palette.surface,
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: const [
                      BoxShadow(color: Color(0x1A111311), blurRadius: 6, offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (value, label) in options)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: value == selected,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(25),
                      onTap: () => onSelected(value),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: Type.body.copyWith(
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: value == selected ? Palette.ink : Palette.graphite,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

InputDecoration searchDecoration(String hint) =>
    InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search_rounded, size: 22));

/// A date that is picked from a calendar rather than typed. It can be cleared.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.clearable = true,
  });
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: firstDate ?? DateTime(now.year - 2),
          lastDate: lastDate ?? DateTime(now.year + 5),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: value != null && clearable
              ? TextButton(onPressed: () => onChanged(null), child: const Text('Clear'))
              : null,
        ),
        child: Text(
          value == null ? 'Not set' : shortDate(value!, now),
          style: Type.body.copyWith(color: value == null ? Palette.mute : Palette.ink),
        ),
      ),
    );
  }
}
