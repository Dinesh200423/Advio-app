import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/tax.dart';
import '../../domain/enums.dart';
import '../../ui/inputs.dart';
import '../../ui/line_items.dart';
import '../../ui/state_picker.dart';
import '../../ui/widgets.dart';
import 'numbering.dart';

class QuotationFormScreen extends ConsumerStatefulWidget {
  const QuotationFormScreen({super.key, this.quotationId, this.customerId});
  final String? quotationId;
  final String? customerId;
  @override
  ConsumerState<QuotationFormScreen> createState() => _QuotationFormScreenState();
}

class _QuotationFormScreenState extends ConsumerState<QuotationFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Quotation? _existing = widget.quotationId == null
      ? null
      : ref.read(quotationsProvider.notifier).find(widget.quotationId!);
  late final Business _business = ref.read(businessProvider);
  late String? _customerId = _existing?.customerId ?? widget.customerId;
  late DateTime _date = _existing?.date ?? ref.read(nowProvider);
  late DateTime _validUntil =
      _existing?.validUntil ?? ref.read(nowProvider).add(const Duration(days: 14));
  late final _discount = TextEditingController(
    text: (_existing?.discount ?? 0) == 0 ? '' : _existing!.discount.toStringAsFixed(0),
  );
  late final _tax = TextEditingController(text: _plain(_existing?.taxRate ?? _business.taxRate));
  late final _terms = TextEditingController(text: _existing?.terms ?? _business.terms);
  late List<LineItem> _items = _existing?.items ?? const [];
  String? _itemsError;
  late String _place = _existing?.placeOfSupply ?? _stateOf(_customerId);

  String _stateOf(String? customerId) =>
      ref.read(customersProvider.notifier).find(customerId ?? '')?.stateCode ?? '';

  bool get _gst => _business.taxLabel.trim().toUpperCase() == 'GST';
  TaxMode get _mode => taxModeFor(
    taxLabel: _business.taxLabel,
    businessState: _business.stateCode,
    placeOfSupply: _place,
  );

  static String _plain(double v) =>
      v == 0 ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  @override
  void dispose() {
    _discount.dispose();
    _tax.dispose();
    _terms.dispose();
    super.dispose();
  }

  double get _discountValue => double.tryParse(_discount.text.replaceAll(',', '').trim()) ?? 0;
  double get _taxValue => double.tryParse(_tax.text.trim()) ?? 0;

  void _save() {
    final valid = _form.currentState!.validate();
    final lines = _items.where((i) => i.description.isNotEmpty || i.rate > 0).toList();
    final bad =
        lines.isEmpty || lines.any((i) => i.description.isEmpty || i.rate <= 0 || i.quantity <= 0);
    setState(
      () => _itemsError = bad
          ? 'Every item needs a description, a quantity above zero and a rate above zero.'
          : null,
    );
    if (!valid || bad) return;

    final notifier = ref.read(quotationsProvider.notifier);
    final quotation = Quotation(
      id: _existing?.id ?? newId(),
      number:
          _existing?.number ??
          nextNumber(_business.quotePrefix, ref.read(quotationsProvider).map((q) => q.number)),
      customerId: _customerId!,
      date: _date,
      validUntil: _validUntil,
      items: lines,
      discount: _discountValue,
      taxRate: _taxValue,
      terms: _terms.text.trim(),
      placeOfSupply: _gst ? _place : '',
      status: _existing?.status ?? QuotationStatus.draft,
    );
    if (_existing == null) {
      notifier.add(quotation);
      context.pushReplacement('/billing/quotations/${quotation.id}');
    } else {
      notifier.update(quotation);
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref
        .watch(customersProvider)
        .where((c) => !c.archived || c.id == _customerId)
        .toList();
    final editing = _existing != null;
    final totals = Totals(_items, _discountValue, _taxValue);

    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit ${_existing.number}' : 'New quotation')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: customers.any((c) => c.id == _customerId) ? _customerId : null,
                    decoration: const InputDecoration(labelText: 'Customer'),
                    hint: const Text('Choose a customer'),
                    items: [
                      for (final c in customers)
                        DropdownMenuItem(value: c.id, child: Text(c.displayName)),
                    ],
                    validator: (v) => v == null ? 'Choose who this quotation is for.' : null,
                    onChanged: (v) => setState(() {
                      _customerId = v;
                      _place = _stateOf(v);
                    }),
                  ),
                  if (customers.isEmpty)
                    Row(
                      children: [
                        const Expanded(
                          child: Text('You have no customers yet.', style: Type.small),
                        ),
                        TextButton(
                          onPressed: () => context.push('/customers/new'),
                          child: const Text('Add a customer'),
                        ),
                      ],
                    ),
                  if (_gst) ...[
                    const SizedBox(height: Gap.md),
                    StatePicker(
                      label: 'Place of supply',
                      value: _place,
                      helper: _business.stateCode.isEmpty
                          ? 'Set your business state in Settings to split GST into CGST and SGST.'
                          : 'Same state as yours: CGST + SGST. Another state: IGST.',
                      onChanged: (v) => setState(() => _place = v),
                    ),
                  ],
                  const SizedBox(height: Gap.md),
                  Row(
                    children: [
                      Expanded(
                        child: DateField(
                          label: 'Date',
                          value: _date,
                          clearable: false,
                          onChanged: (d) => setState(() {
                            _date = d!;
                            if (_validUntil.isBefore(_date)) _validUntil = _date;
                          }),
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: DateField(
                          label: 'Valid until',
                          value: _validUntil,
                          clearable: false,
                          firstDate: _date,
                          onChanged: (d) => setState(() => _validUntil = d!),
                        ),
                      ),
                    ],
                  ),
                  const SectionHeader('Items'),
                  LineItemsEditor(
                    initial: _items,
                    currency: _business.currency,
                    gst: _gst,
                    catalog: ref.watch(catalogProvider),
                    documentRate: _taxValue,
                    onChanged: (items) => setState(() => _items = items),
                  ),
                  if (_itemsError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.sm),
                      child: Text(_itemsError!, style: Type.micro.copyWith(color: Palette.clay)),
                    ),
                  const SizedBox(height: Gap.lg),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _discount,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Discount (${_business.currency})',
                          ),
                          onChanged: (_) => setState(() {}),
                          validator: (v) =>
                              (v == null ||
                                  v.trim().isEmpty ||
                                  double.tryParse(v.replaceAll(',', '').trim()) != null)
                              ? null
                              : 'Enter a number.',
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: TextFormField(
                          controller: _tax,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: '${_business.taxLabel} (%)'),
                          onChanged: (_) => setState(() {}),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty || double.tryParse(v.trim()) != null)
                              ? null
                              : 'Enter a number.',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.md),
                  TotalsBlock(
                    totals: totals,
                    currency: _business.currency,
                    taxLabel: _business.taxLabel,
                    mode: _mode,
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _terms,
                    minLines: 3,
                    maxLines: 8,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Terms', alignLabelWithHint: true),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _save,
                    child: Text(editing ? 'Save changes' : 'Save as draft'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
