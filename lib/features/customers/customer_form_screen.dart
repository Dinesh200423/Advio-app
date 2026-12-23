import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/tax.dart';
import '../../ui/state_picker.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show emailField, requiredField;
import '../leads/duplicates.dart';

class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({super.key, this.customerId});
  final String? customerId;
  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Customer? _existing = widget.customerId == null
      ? null
      : ref.read(customersProvider.notifier).find(widget.customerId!);
  late final _name = TextEditingController(text: _existing?.name);
  late final _company = TextEditingController(text: _existing?.company);
  late final _phone = TextEditingController(text: _existing?.phone);
  late final _email = TextEditingController(text: _existing?.email);
  late final _taxId = TextEditingController(text: _existing?.taxId);
  late String _state = knownState(_existing?.stateCode ?? '');
  late final _address = TextEditingController(text: _existing?.address);
  late final _notes = TextEditingController(text: _existing?.notes);

  @override
  void dispose() {
    for (final c in [_name, _company, _phone, _email, _taxId, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final duplicates = findDuplicates(
      phone: _phone.text,
      email: _email.text,
      leads: ref.read(leadsProvider),
      customers: ref.read(customersProvider),
      ignoreLeadId: _existing?.leadId,
      ignoreCustomerId: _existing?.id,
    );
    if (duplicates.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('This may already exist'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final d in duplicates)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.xs),
                  child: Text('${d.label} (${d.reason})', style: Type.body),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Go back'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save anyway'),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }

    final notifier = ref.read(customersProvider.notifier);
    if (_existing == null) {
      final customer = Customer(
        id: newId(),
        name: _name.text.trim(),
        company: _company.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        address: _address.text.trim(),
        taxId: cleanTaxId(_taxId.text),
        stateCode: _state.isNotEmpty ? _state : stateFromGstin(_taxId.text),
        notes: _notes.text.trim(),
        createdAt: ref.read(nowProvider),
      );
      notifier.add(customer);
      context.pushReplacement('/customers/${customer.id}');
    } else {
      notifier.update(
        _existing.copyWith(
          name: _name.text.trim(),
          company: _company.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          address: _address.text.trim(),
          taxId: cleanTaxId(_taxId.text),
          stateCode: _state.isNotEmpty ? _state : stateFromGstin(_taxId.text),
          notes: _notes.text.trim(),
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = _existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit customer' : 'New customer')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Contact name'),
                    validator: (v) => requiredField(v, 'Enter the contact name.'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _company,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Company (optional)'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? null : emailField(v),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _taxId,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: '${taxIdName(ref.watch(businessProvider).taxLabel)} (optional)',
                      helperText: 'Printed under "Bill to" on their documents.',
                    ),
                    validator: (v) =>
                        validateTaxId(v, taxLabel: ref.read(businessProvider).taxLabel),
                    onChanged: (v) {
                      final found = stateFromGstin(v);
                      if (found.isNotEmpty && found != _state) setState(() => _state = found);
                    },
                  ),
                  if (ref.watch(businessProvider).taxLabel.trim().toUpperCase() == 'GST') ...[
                    const SizedBox(height: Gap.md),
                    StatePicker(
                      label: 'State',
                      value: _state,
                      helper: 'Where they are. Used as the place of supply on new bills.',
                      onChanged: (v) => setState(() => _state = v),
                    ),
                  ],
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _address,
                    minLines: 2,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Address (shown on quotations and invoices)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _notes,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Notes', alignLabelWithHint: true),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _save,
                    child: Text(editing ? 'Save changes' : 'Save customer'),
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
