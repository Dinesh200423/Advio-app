import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/tokens.dart';
import '../../data/backend/backend.dart';
import '../../data/logo.dart';
import '../../data/session.dart';
import '../../domain/tax.dart';
import '../../ui/state_picker.dart';
import '../../ui/logo_picker.dart';
import '../auth/auth_layout.dart';

const businessTypes = [
  'Freelancer',
  'Digital marketing agency',
  'Photography studio',
  'Web development agency',
  'Interior design business',
  'Other service business',
];

const currencies = {
  'INR': 'Indian rupee (₹)',
  'USD': 'US dollar (\$)',
  'EUR': 'Euro (€)',
  'GBP': 'British pound (£)',
  'AED': 'UAE dirham (AED)',
};

const timezones = [
  'Asia/Kolkata',
  'Asia/Dubai',
  'Asia/Singapore',
  'Europe/London',
  'America/New_York',
  'America/Los_Angeles',
  'Australia/Sydney',
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _taxId = TextEditingController();
  String _state = '';
  final _taxRate = TextEditingController(text: '18');
  PickedImage? _logo;
  bool _chargesTax = false;
  String _type = businessTypes.first;
  String _currency = 'INR';
  String _timezone = 'Asia/Kolkata';

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _taxId.dispose();
    _taxRate.dispose();
    super.dispose();
  }

  bool _busy = false;
  String? _error;

  ({String name, double rate}) get _tax => defaultTaxFor(_currency);

  void _setCurrency(String c) => setState(() {
    _currency = c;
    _taxRate.text = _plainRate(defaultTaxFor(c).rate);
  });

  static String _plainRate(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  Future<void> _pickLogo() async {
    final image = await ref.read(logoPickerProvider)();
    if (image == null) return;
    if (image.bytes.length > maxLogoBytes) {
      setState(() => _error = 'That picture is too big. Choose one under 1 MB.');
      return;
    }
    setState(() {
      _logo = image;
      _error = null;
    });
  }

  Future<void> _start() async {
    if (_busy || !_form.currentState!.validate()) return;
    final session = ref.read(sessionProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final business = ref
          .read(businessProvider)
          .copyWith(
            name: _name.text.trim(),
            type: _type,
            currency: _currency,
            timezone: _timezone,
            phone: _phone.text.trim(),
            email: session.email,
            address: _address.text.trim(),
            taxLabel: _tax.name,
            taxRate: _chargesTax ? double.parse(_taxRate.text.trim()) : 0,
            taxId: _chargesTax ? cleanTaxId(_taxId.text) : '',
            stateCode: _chargesTax
                ? (_state.isNotEmpty ? _state : stateFromGstin(_taxId.text))
                : '',
          );
      // Shown straight away; for a real account the server's copy replaces it once created.
      ref.read(businessProvider.notifier).save(business);
      await ref.read(sessionProvider.notifier).finishOnboarding(business, logo: _logo);
    } on BackendFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Set up your business',
      subtitle: 'This takes a minute. You can change all of it later in Settings.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Business name'),
                validator: (v) => requiredField(v, 'Enter your business name.'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: Gap.md),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'What kind of business is it?'),
                items: [for (final t in businessTypes) DropdownMenuItem(value: t, child: Text(t))],
                onChanged: (v) => setState(() => _type = v!),
              ),
              const SizedBox(height: Gap.md),
              LogoPicker(
                bytes: _logo?.bytes,
                onPick: _pickLogo,
                onRemove: () => setState(() => _logo = null),
              ),
              const SizedBox(height: Gap.xs),
              const Text(
                'Optional. Printed on your quotations and invoices. You can add it later in Settings.',
                style: Type.micro,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Business phone (optional)'),
              ),
              const SizedBox(height: Gap.md),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _currency,
                decoration: const InputDecoration(labelText: 'Currency'),
                items: [
                  for (final c in currencies.entries)
                    DropdownMenuItem(value: c.key, child: Text(c.value)),
                ],
                onChanged: (v) => _setCurrency(v!),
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
              TextFormField(
                controller: _address,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Business address (optional)',
                  helperText: 'Printed on your quotations and invoices.',
                ),
              ),
              const SizedBox(height: Gap.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _chargesTax,
                onChanged: (v) => setState(() => _chargesTax = v),
                title: Text('I charge ${_tax.name} on my bills'),
                subtitle: const Text('You can change this any time in Settings.'),
              ),
              if (_chargesTax) ...[
                const SizedBox(height: Gap.sm),
                TextFormField(
                  controller: _taxId,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: '${taxIdName(_tax.name)} (optional)',
                    helperText: 'Printed on your bills. You can add it later.',
                  ),
                  validator: (v) => validateTaxId(v, taxLabel: _tax.name),
                  onChanged: (v) {
                    final found = stateFromGstin(v);
                    if (found.isNotEmpty && found != _state) setState(() => _state = found);
                  },
                ),
                if (_tax.name.toUpperCase() == 'GST') ...[
                  const SizedBox(height: Gap.md),
                  StatePicker(
                    label: 'Your state',
                    value: _state,
                    helper: 'Used to split GST into CGST + SGST or IGST on your bills.',
                    onChanged: (v) => setState(() => _state = v),
                  ),
                ],
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: _taxRate,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Default ${_tax.name} rate (%)'),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    return n == null || n < 0 || n > 100 ? 'Enter 0 to 100.' : null;
                  },
                ),
              ],
              const SizedBox(height: Gap.lg),
              FormError(_error),
              FilledButton(
                onPressed: _busy ? null : _start,
                child: Text(_busy ? 'Setting up…' : 'Start 7-day free trial'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
