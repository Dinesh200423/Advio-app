import 'package:material_ui/material_ui.dart';

import '../app/tokens.dart';
import '../domain/entities.dart';
import 'format.dart';

/// Edits the lines of a quotation or invoice. It keeps its own text controllers and reports
/// the current list every time anything changes.
class LineItemsEditor extends StatefulWidget {
  const LineItemsEditor({
    super.key,
    required this.initial,
    required this.currency,
    required this.onChanged,
  });
  final List<LineItem> initial;
  final String currency;
  final ValueChanged<List<LineItem>> onChanged;

  @override
  State<LineItemsEditor> createState() => _LineItemsEditorState();
}

class _Row {
  _Row({String description = '', String quantity = '1', String rate = ''})
    : description = TextEditingController(text: description),
      quantity = TextEditingController(text: quantity),
      rate = TextEditingController(text: rate);
  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController rate;

  LineItem toItem() => LineItem(
    description: description.text.trim(),
    quantity: double.tryParse(quantity.text.trim()) ?? 0,
    rate: double.tryParse(rate.text.replaceAll(',', '').trim()) ?? 0,
  );

  void dispose() {
    description.dispose();
    quantity.dispose();
    rate.dispose();
  }
}

String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

class _LineItemsEditorState extends State<LineItemsEditor> {
  late final List<_Row> _rows = widget.initial.isEmpty
      ? [_Row()]
      : [
          for (final i in widget.initial)
            _Row(description: i.description, quantity: _plain(i.quantity), rate: _plain(i.rate)),
        ];

  @override
  void initState() {
    super.initState();
    // Let the parent know the starting lines, so its totals are right before anything is typed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _notify());
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _notify() => widget.onChanged([for (final r in _rows) r.toItem()]);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _rows.length; i++) ...[
          if (i > 0) const Divider(height: Gap.lg),
          TextField(
            controller: _rows[i].description,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Item ${i + 1}'),
            onChanged: (_) => _notify(),
          ),
          const SizedBox(height: Gap.sm),
          Row(
            children: [
              SizedBox(
                width: 84,
                child: TextField(
                  controller: _rows[i].quantity,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qty'),
                  onChanged: (_) {
                    _notify();
                    setState(() {});
                  },
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: TextField(
                  controller: _rows[i].rate,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Rate'),
                  onChanged: (_) {
                    _notify();
                    setState(() {});
                  },
                ),
              ),
              const SizedBox(width: Gap.md),
              SizedBox(
                width: 96,
                child: Text(
                  money(_rows[i].toItem().amount, widget.currency),
                  textAlign: TextAlign.right,
                  style: Type.figure,
                ),
              ),
            ],
          ),
          if (_rows.length > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  setState(() => _rows.removeAt(i).dispose());
                  _notify();
                },
                child: Text('Remove item ${i + 1}'),
              ),
            ),
        ],
        const SizedBox(height: Gap.sm),
        OutlinedButton(
          onPressed: () {
            setState(() => _rows.add(_Row()));
            _notify();
          },
          child: const Text('Add item'),
        ),
      ],
    );
  }
}

/// Subtotal, discount, tax and total, right-aligned like the figures on a printed document.
class TotalsBlock extends StatelessWidget {
  const TotalsBlock({
    super.key,
    required this.totals,
    required this.currency,
    this.taxLabel = 'Tax',
  });
  final Totals totals;
  final String currency;
  final String taxLabel;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: strong ? Type.heading : Type.small)),
          Text(
            value,
            style: strong
                ? Type.heading.copyWith(fontFeatures: const [FontFeature.tabularFigures()])
                : Type.figure,
          ),
        ],
      ),
    );
    return Column(
      children: [
        line('Subtotal', money(totals.subtotal, currency)),
        if (totals.discount > 0) line('Discount', '−${money(totals.discount, currency)}'),
        if (totals.taxRate > 0)
          line('$taxLabel (${_plain(totals.taxRate)}%)', money(totals.tax, currency)),
        const Divider(height: Gap.md),
        line('Total', money(totals.total, currency), strong: true),
      ],
    );
  }
}
