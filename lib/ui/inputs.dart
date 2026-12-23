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
      child: Row(
        children: [
          for (final (value, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: Gap.sm),
              child: Semantics(
                button: true,
                selected: value == selected,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => onSelected(value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: value == selected ? Palette.ink : Colors.transparent,
                      border: Border.all(color: value == selected ? Palette.ink : Palette.line),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      countOf == null ? label : '$label ${countOf!(value)}',
                      style: Type.small.copyWith(
                        color: value == selected ? Colors.white : Palette.ink,
                        fontWeight: FontWeight.w500,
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
      borderRadius: BorderRadius.circular(10),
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
