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

/// Creates or edits a draft invoice. With a [quotationId] it starts from that quotation's
/// customer, items, discount, tax and terms; without one it starts blank.
class InvoiceFormScreen extends ConsumerStatefulWidget {
  const InvoiceFormScreen({super.key, this.invoiceId, this.quotationId, this.customerId});
  final String? invoiceId;
  final String? quotationId;
  final String? customerId;
  @override
  ConsumerState<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends ConsumerState<InvoiceFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Invoice? _existing = widget.invoiceId == null
      ? null
      : ref.read(invoicesProvider.notifier).find(widget.invoiceId!);
  late final Quotation? _quotation = ref
      .read(quotationsProvider.notifier)
      .find(_existing?.quotationId ?? widget.quotationId ?? '');
  late final Business _business = ref.read(businessProvider);
  late String? _customerId = _existing?.customerId ?? _quotation?.customerId ?? widget.customerId;
  late DateTime _issued = _existing?.issueDate ?? ref.read(nowProvider);
  late DateTime _due = _existing?.dueDate ?? ref.read(nowProvider).add(const Duration(days: 15));
  late final _discount = TextEditingController(
    text: _plain(_existing?.discount ?? _quotation?.discount ?? 0),
  );
  late final _tax = TextEditingController(
    text: _plain(_existing?.taxRate ?? _quotation?.taxRate ?? _business.taxRate),
  );
  late final _terms = TextEditingController(
    text: _existing?.terms ?? _quotation?.terms ?? _business.terms,
  );
  late List<LineItem> _items = _existing?.items ?? _quotation?.items ?? const [];
  String? _itemsError;
  late String _place =
      _existing?.placeOfSupply ?? _quotation?.placeOfSupply ?? _stateOf(_customerId);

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

    final invoice = Invoice(
      id: _existing?.id ?? newId(),
      number:
          _existing?.number ??
          nextNumber(_business.invoicePrefix, ref.read(invoicesProvider).map((i) => i.number)),
      customerId: _customerId!,
      quotationId: _existing?.quotationId ?? _quotation?.id,
      issueDate: _issued,
      dueDate: _due,
      items: lines,
      discount: _discountValue,
      taxRate: _taxValue,
      terms: _terms.text.trim(),
      placeOfSupply: _gst ? _place : '',
      status: _existing?.status ?? InvoiceStatus.draft,
    );
    final notifier = ref.read(invoicesProvider.notifier);
    if (_existing == null) {
      notifier.add(invoice);
      context.pushReplacement('/billing/invoices/${invoice.id}');
    } else {
      notifier.update(invoice);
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
      appBar: AppBar(title: Text(editing ? 'Edit ${_existing.number}' : 'New invoice')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_quotation != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.md),
                      child: Text('Based on quotation ${_quotation.number}.', style: Type.small),
                    ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: customers.any((c) => c.id == _customerId) ? _customerId : null,
                    decoration: const InputDecoration(labelText: 'Customer'),
                    hint: const Text('Choose a customer'),
                    items: [
                      for (final c in customers)
                        DropdownMenuItem(value: c.id, child: Text(c.displayName)),
                    ],
                    validator: (v) => v == null ? 'Choose who this invoice is for.' : null,
                    onChanged: _quotation == null
                        ? (v) => setState(() {
                            _customerId = v;
                            _place = _stateOf(v);
                          })
                        : null,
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
                          label: 'Issued on',
                          value: _issued,
                          clearable: false,
                          onChanged: (d) => setState(() {
                            _issued = d!;
                            if (_due.isBefore(_issued)) _due = _issued;
                          }),
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: DateField(
                          label: 'Due on',
                          value: _due,
                          clearable: false,
                          firstDate: _issued,
                          onChanged: (d) => setState(() => _due = d!),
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
