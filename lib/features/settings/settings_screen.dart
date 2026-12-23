import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/permissions.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show emailField, requiredField;
import '../onboarding/onboarding_screen.dart' show businessTypes, currencies, timezones;

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  late final _b = ref.read(businessProvider);
  late final _name = TextEditingController(text: _b.name);
  late final _email = TextEditingController(text: _b.email);
  late final _phone = TextEditingController(text: _b.phone);
  late final _address = TextEditingController(text: _b.address);
  late final _taxLabel = TextEditingController(text: _b.taxLabel);
  late final _taxRate = TextEditingController(text: _plain(_b.taxRate));
  late final _quotePrefix = TextEditingController(text: _b.quotePrefix);
  late final _invoicePrefix = TextEditingController(text: _b.invoicePrefix);
  late final _terms = TextEditingController(text: _b.terms);
  late String _type = businessTypes.contains(_b.type) ? _b.type : businessTypes.last;
  late String _currency = currencies.containsKey(_b.currency) ? _b.currency : 'INR';
  late String _timezone = timezones.contains(_b.timezone) ? _b.timezone : timezones.first;

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _phone,
      _address,
      _taxLabel,
      _taxRate,
      _quotePrefix,
      _invoicePrefix,
      _terms,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    ref
        .read(businessProvider.notifier)
        .save(
          _b.copyWith(
            name: _name.text.trim(),
            type: _type,
            currency: _currency,
            timezone: _timezone,
            email: _email.text.trim(),
            phone: _phone.text.trim(),
            address: _address.text.trim(),
            taxLabel: _taxLabel.text.trim(),
            taxRate: double.parse(_taxRate.text.trim()),
            quotePrefix: _quotePrefix.text.trim().toUpperCase(),
            invoicePrefix: _invoicePrefix.text.trim().toUpperCase(),
            terms: _terms.text.trim(),
          ),
        );
    _leave();
  }

  /// Back to where the person came from, or to More when the page was opened directly.
  void _leave() => context.canPop() ? context.pop() : context.go('/more');

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentMemberProvider);
    if (!me.role.canEditSettings) {
      return Scaffold(
        appBar: AppBar(title: const Text('Business settings')),
        body: const SafeArea(
          child: Frame(
            child: Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: EmptyNote(
                title: 'Only owners and admins change settings',
                body: 'Ask your owner or an admin if something here needs to change.',
              ),
            ),
          ),
        ),
      );
    }

    String? prefix(String? v) {
      final t = (v ?? '').trim();
      if (t.isEmpty) return 'Enter a prefix.';
      if (!RegExp(r'^[A-Za-z]{1,6}$').hasMatch(t)) return 'Use 1 to 6 letters.';
      return null;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Business settings')),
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
                    decoration: const InputDecoration(labelText: 'Business name'),
                    validator: (v) => requiredField(v, 'Enter your business name.'),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Type of business'),
                    items: [
                      for (final t in businessTypes) DropdownMenuItem(value: t, child: Text(t)),
                    ],
                    onChanged: (v) => setState(() => _type = v!),
                  ),
                  const SectionHeader('Contact details on documents'),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? null : emailField(v),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _address,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  const SectionHeader('Money and time'),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _currency,
                    decoration: const InputDecoration(labelText: 'Currency'),
                    items: [
                      for (final e in currencies.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _currency = v!),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _timezone,
                    decoration: const InputDecoration(labelText: 'Time zone'),
                    items: [for (final t in timezones) DropdownMenuItem(value: t, child: Text(t))],
                    onChanged: (v) => setState(() => _timezone = v!),
                  ),
                  const SizedBox(height: Gap.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _taxLabel,
                          decoration: const InputDecoration(labelText: 'Tax name'),
                          validator: (v) => requiredField(v, 'Enter a name, such as GST.'),
                        ),
                      ),
                      const SizedBox(width: Gap.md),
                      Expanded(
                        child: TextFormField(
                          controller: _taxRate,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Default rate (%)'),
                          validator: (v) {
                            final n = double.tryParse((v ?? '').trim());
                            return n == null || n < 0 || n > 100 ? 'Enter 0 to 100.' : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SectionHeader('Numbering and terms'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _quotePrefix,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(labelText: 'Quotation prefix'),
                          validator: prefix,
                        ),
                      ),
                      const SizedBox(width: Gap.md),
                      Expanded(
                        child: TextFormField(
                          controller: _invoicePrefix,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(labelText: 'Invoice prefix'),
                          validator: prefix,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(
                    'Existing documents keep their numbers. New ones use the new prefix.',
                    style: Type.micro,
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _terms,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Default terms',
                      helperText: 'Pre-filled on every new quotation and invoice.',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(onPressed: _save, child: const Text('Save settings')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
