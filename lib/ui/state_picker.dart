import 'package:material_ui/material_ui.dart';

import '../domain/tax.dart';

/// Chooses a state by its GST code. An empty value means "not set".
class StatePicker extends StatelessWidget {
  const StatePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'State',
    this.helper,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final String label;
  final String? helper;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    // A new key makes the dropdown show a value that was set from outside, such as from a GSTIN.
    key: ValueKey(value),
    isExpanded: true,
    initialValue: knownState(value),
    decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 2),
    items: [
      const DropdownMenuItem(value: '', child: Text('Not set')),
      for (final e in gstStates.entries)
        DropdownMenuItem(
          value: e.key,
          child: Text('${e.value} (${e.key})', overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => onChanged(v ?? ''),
  );
}
