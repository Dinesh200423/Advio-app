import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/tokens.dart';
import '../../data/backend/backend.dart';
import '../../data/session.dart';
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
  String _type = businessTypes.first;
  String _currency = 'INR';
  String _timezone = 'Asia/Kolkata';

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool _busy = false;
  String? _error;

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
          );
      // Shown straight away; for a real account the server's copy replaces it once created.
      ref.read(businessProvider.notifier).save(business);
      await ref.read(sessionProvider.notifier).finishOnboarding(business);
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
