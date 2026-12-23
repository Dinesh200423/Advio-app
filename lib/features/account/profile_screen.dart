import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show requiredField;

/// The signed-in person's own details. Changing the password needs the backend and comes later.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final _me = ref.read(currentMemberProvider);
  late final _name = TextEditingController(text: _me.name);
  late final _phone = TextEditingController(text: _me.phone);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    ref
        .read(membersProvider.notifier)
        .update(_me.copyWith(name: _name.text.trim(), phone: _phone.text.trim()));
    context.canPop() ? context.pop() : context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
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
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: (v) => requiredField(v, 'Enter your name.'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone (optional)'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    initialValue: _me.email,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      helperText: 'This is your sign-in and cannot change here.',
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  Text('Your role is ${_me.role.label}.', style: Type.small),
                  const SizedBox(height: Gap.lg),
                  FilledButton(onPressed: _save, child: const Text('Save changes')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
