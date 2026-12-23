import '../../data/alerts.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';

/// Records money received against an invoice. This is a record of a payment taken outside
/// ADVIO (cash, UPI, bank transfer), not a way to collect one.
class PaymentFormScreen extends ConsumerStatefulWidget {
  const PaymentFormScreen({super.key, required this.invoiceId});
  final String invoiceId;
  @override
  ConsumerState<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends ConsumerState<PaymentFormScreen> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  late final TextEditingController _amount;
  late DateTime _date = ref.read(nowProvider);
  PaymentMethod _method = PaymentMethod.upi;

  @override
  void initState() {
    super.initState();
    final view = ref.read(invoiceViewsProvider).where((v) => v.invoice.id == widget.invoiceId);
    final balance = view.isEmpty ? 0.0 : view.first.balance;
    _amount = TextEditingController(
      text: balance == balance.roundToDouble()
          ? balance.toStringAsFixed(0)
          : balance.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save(double balance) {
    if (!_form.currentState!.validate()) return;
    final payment = Payment(
      id: newId(),
      invoiceId: widget.invoiceId,
      amount: double.parse(_amount.text.replaceAll(',', '').trim()),
      date: _date,
      method: _method,
      note: _note.text.trim(),
    );
    ref.read(paymentsProvider.notifier).add(payment);
    final invoice = ref.read(invoicesProvider.notifier).find(widget.invoiceId);
    if (invoice != null) {
      final customer = ref.read(customersProvider.notifier).find(invoice.customerId);
      ref
          .read(alertsProvider)
          .paymentRecorded(
            payment,
            invoice,
            customer?.displayName ?? 'A customer',
            ref.read(businessProvider).currency,
          );
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref
        .watch(invoiceViewsProvider)
        .where((v) => v.invoice.id == widget.invoiceId)
        .firstOrNull;
    final currency = ref.watch(businessProvider).currency;
    if (view == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyNote(title: 'Invoice not found', body: ''),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Record payment')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${view.invoice.number} · ${money(view.balance, currency)} still due',
                    style: Type.small.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Amount received ($currency)'),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '').trim());
                      if (n == null || n <= 0) return 'Enter the amount received.';
                      if (n > view.balance + 0.005) {
                        return 'That is more than the ${money(view.balance, currency)} still due.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: Gap.md),
                  DateField(
                    label: 'Received on',
                    value: _date,
                    clearable: false,
                    lastDate: ref.read(nowProvider),
                    onChanged: (d) => setState(() => _date = d!),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<PaymentMethod>(
                    isExpanded: true,
                    initialValue: _method,
                    decoration: const InputDecoration(labelText: 'Paid by'),
                    items: [
                      for (final m in PaymentMethod.values)
                        DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (v) => setState(() => _method = v!),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _note,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional), such as a reference number',
                    ),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: () => _save(view.balance),
                    child: const Text('Save payment'),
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
