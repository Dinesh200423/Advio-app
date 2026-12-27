import 'package:material_ui/material_ui.dart';

import '../app/tokens.dart';
import '../domain/entities.dart';
import '../domain/tax.dart';
import 'format.dart';

/// Edits the lines of a quotation or invoice. It keeps its own text controllers and reports
/// the current list every time anything changes.
class LineItemsEditor extends StatefulWidget {
  const LineItemsEditor({
    super.key,
    required this.initial,
    required this.currency,
    required this.onChanged,
    this.gst = false,
    this.documentRate = 0,
    this.catalog = const [],
  });
  final List<LineItem> initial;

  /// Shows the HSN/SAC and tax rate fields on each line.
  final bool gst;

  /// The rate lines use unless they have their own. Shown as a hint in the line's rate field.
  final double documentRate;

  /// Saved items that can be picked onto a line. The button is hidden when there are none.
  final List<CatalogItem> catalog;
  final String currency;
  final ValueChanged<List<LineItem>> onChanged;

  @override
  State<LineItemsEditor> createState() => _LineItemsEditorState();
}

class _Row {
  _Row({
    String description = '',
    String quantity = '1',
    String rate = '',
    String hsn = '',
    String taxRate = '',
  }) : description = TextEditingController(text: description),
       quantity = TextEditingController(text: quantity),
       rate = TextEditingController(text: rate),
       hsn = TextEditingController(text: hsn),
       taxRate = TextEditingController(text: taxRate);
  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController rate;
  final TextEditingController hsn;
  final TextEditingController taxRate;

  LineItem toItem() => LineItem(
    description: description.text.trim(),
    quantity: double.tryParse(quantity.text.trim()) ?? 0,
    rate: double.tryParse(rate.text.replaceAll(',', '').trim()) ?? 0,
    hsn: hsn.text.trim(),
    taxRate: double.tryParse(taxRate.text.trim()),
  );

  void dispose() {
    description.dispose();
    quantity.dispose();
    rate.dispose();
    hsn.dispose();
    taxRate.dispose();
  }
}

String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

class _LineItemsEditorState extends State<LineItemsEditor> {
  late final List<_Row> _rows = widget.initial.isEmpty
      ? [_Row()]
      : [
          for (final i in widget.initial)
            _Row(
              description: i.description,
              quantity: _plain(i.quantity),
              rate: _plain(i.rate),
              hsn: i.hsn,
              taxRate: i.taxRate == null ? '' : _plain(i.taxRate!),
            ),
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

  Future<void> _pick(int index) async {
    final item = await showModalBottomSheet<CatalogItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => _CatalogSheet(items: widget.catalog, currency: widget.currency),
    );
    if (item == null || !mounted) return;
    final row = _rows[index];
    final line = item.toLine();
    row.description.text = line.description;
    row.rate.text = _plain(line.rate);
    row.hsn.text = line.hsn;
    row.taxRate.text = line.taxRate == null ? '' : _plain(line.taxRate!);
    if (row.quantity.text.trim().isEmpty) row.quantity.text = '1';
    setState(() {});
    _notify();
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
          if (widget.catalog.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _pick(i),
                child: Text('Pick item ${i + 1} from catalogue'),
              ),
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
          if (widget.gst) ...[
            const SizedBox(height: Gap.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _rows[i].hsn,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'HSN/SAC',
                      errorText: validateHsn(_rows[i].hsn.text),
                    ),
                    onChanged: (_) {
                      _notify();
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: Gap.sm),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _rows[i].taxRate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'GST %',
                      hintText: _plain(widget.documentRate),
                    ),
                    onChanged: (_) {
                      _notify();
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
          ],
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
        if (widget.gst) ...[
          const SizedBox(height: Gap.sm),
          const Text(
            'HSN/SAC is the GST code for what you sell. Leave it blank if you are not sure.',
            style: Type.micro,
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
    this.mode = TaxMode.single,
  });
  final Totals totals;
  final String currency;
  final String taxLabel;

  /// How the tax is split. [TaxMode.single] shows one line.
  final TaxMode mode;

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
        ...taxLines(totals, taxLabel, mode, currency, line),
        const Divider(height: Gap.md),
        line('Total', money(totals.total, currency), strong: true),
      ],
    );
  }
}

/// The tax lines for a total: one line, or CGST + SGST, or IGST. Shared by the screens and the PDF
/// so they always agree. [line] draws one label and value.
List<T> taxLines<T>(
  Totals totals,
  String taxLabel,
  TaxMode mode,
  String currency,
  T Function(String label, String value) line,
) {
  if (totals.tax <= 0) return const [];
  final rate = totals.uniformRate;
  String named(String name, double divisor) =>
      rate == null ? name : '$name (${_plain(rate / divisor)}%)';
  return switch (mode) {
    TaxMode.single => [
      line(rate == null ? taxLabel : '$taxLabel (${_plain(rate)}%)', money(totals.tax, currency)),
    ],
    TaxMode.intra => [
      line(named('CGST', 2), money(totals.cgst(mode), currency)),
      line(named('SGST', 2), money(totals.sgst(mode), currency)),
    ],
    TaxMode.inter => [line(named('IGST', 1), money(totals.igst(mode), currency))],
  };
}

/// "2 × ₹5,000" with the HSN/SAC code and the line's own rate when it has them.
String itemSubtitle(LineItem i, String currency) {
  final qty = i.quantity == i.quantity.roundToDouble()
      ? i.quantity.toStringAsFixed(0)
      : '${i.quantity}';
  return [
    '$qty × ${money(i.rate, currency)}',
    if (i.hsn.isNotEmpty) 'HSN/SAC ${i.hsn}',
    if (i.taxRate != null) '${_plain(i.taxRate!)}%',
  ].join('  ·  ');
}

class _CatalogSheet extends StatefulWidget {
  const _CatalogSheet({required this.items, required this.currency});
  final List<CatalogItem> items;
  final String currency;
  @override
  State<_CatalogSheet> createState() => _CatalogSheetState();
}

class _CatalogSheetState extends State<_CatalogSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final i in widget.items)
        if (!i.archived && (_q.isEmpty || '${i.name} ${i.description}'.toLowerCase().contains(_q)))
          i,
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          Gap.lg,
          0,
          Gap.lg,
          Gap.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Pick an item', style: Type.heading),
            const SizedBox(height: Gap.sm),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search items',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
            const SizedBox(height: Gap.sm),
            Flexible(
              child: shown.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(Gap.lg),
                      child: Text('No items match.', style: Type.small),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final i in shown)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(i.name),
                            subtitle: Text(
                              i.unit.isEmpty
                                  ? money(i.rate, widget.currency)
                                  : '${money(i.rate, widget.currency)} / ${i.unit}',
                            ),
                            onTap: () => Navigator.pop(context, i),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
