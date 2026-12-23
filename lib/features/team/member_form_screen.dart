import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/backend/backend.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show emailField, requiredField;
import 'team_screen.dart' show roleSummary;

/// Adds a person or edits one. The rules about who may change whom live in [RolePermissions].
class MemberFormScreen extends ConsumerStatefulWidget {
  const MemberFormScreen({super.key, this.memberId});
  final String? memberId;
  @override
  ConsumerState<MemberFormScreen> createState() => _MemberFormScreenState();
}

class _MemberFormScreenState extends ConsumerState<MemberFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Member? _existing = widget.memberId == null
      ? null
      : ref.read(membersProvider.notifier).find(widget.memberId!);
  late final _name = TextEditingController(text: _existing?.name);
  late final _email = TextEditingController(text: _existing?.email);
  late final _phone = TextEditingController(text: _existing?.phone);
  late Role _role = _existing?.role ?? Role.staff;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _saving = false;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final notifier = ref.read(membersProvider.notifier);
    if (_existing == null) {
      setState(() => _saving = true);
      try {
        await notifier.invite(
          name: _name.text.trim(),
          email: _email.text.trim(),
          phone: _phone.text.trim(),
          role: _role,
        );
      } on BackendFailure catch (e) {
        if (mounted) {
          setState(() => _saving = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${_name.text.trim()} was added to the team.')));
      }
    } else {
      notifier.update(
        _existing.copyWith(name: _name.text.trim(), phone: _phone.text.trim(), role: _role),
      );
    }
    if (mounted) _leave();
  }

  Future<void> _toggleActive(Member m) async {
    if (m.active) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Deactivate ${m.firstName}?'),
          content: const Text(
            'They can no longer sign in. Their leads, tasks and history stay in the workspace, and you can reactivate them later.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Deactivate'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    ref.read(membersProvider.notifier).update(m.copyWith(active: !m.active));
    _leave();
  }

  /// Back to where the person came from, or to More when the page was opened directly.
  void _leave() => context.canPop() ? context.pop() : context.go('/more');

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentMemberProvider);
    final existing = _existing;
    final editing = existing != null;
    final isOwner = existing?.role == Role.owner;
    final isMe = existing?.id == me.id;
    final allowed = !me.role.canManageTeam
        ? false
        : (!editing || isMe || me.role.canManage(existing.role));

    if (!allowed) {
      return Scaffold(
        appBar: AppBar(title: const Text('Team member')),
        body: const SafeArea(
          child: Frame(
            child: Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: EmptyNote(
                title: 'You cannot change this person',
                body: 'Admins manage managers and staff. Only the owner can change an admin.',
              ),
            ),
          ),
        ),
      );
    }

    // Nobody changes their own role, and the owner's role never changes.
    final roleLocked = editing && (isMe || isOwner);
    final roles = roleLocked ? [existing.role] : me.role.canAssign;

    return Scaffold(
      appBar: AppBar(title: Text(editing ? existing.name : 'Add person')),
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
                    validator: (v) => requiredField(v, 'Enter their name.'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    readOnly: editing,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      helperText: editing ? 'The email is their sign-in and cannot change.' : null,
                    ),
                    validator: (v) {
                      final bad = emailField(v);
                      if (bad != null) return bad;
                      final taken = ref
                          .read(membersProvider)
                          .any(
                            (m) =>
                                m.id != existing?.id &&
                                m.email.toLowerCase() == v!.trim().toLowerCase(),
                          );
                      return taken ? 'Someone with this email is already on the team.' : null;
                    },
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone (optional)'),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<Role>(
                    isExpanded: true,
                    initialValue: _role,
                    decoration: InputDecoration(
                      labelText: 'Role',
                      helperText: roleLocked
                          ? (isMe
                                ? 'You cannot change your own role.'
                                : 'The owner role cannot be changed.')
                          : roleSummary[_role],
                      helperMaxLines: 3,
                    ),
                    items: [
                      for (final r in roles) DropdownMenuItem(value: r, child: Text(r.label)),
                    ],
                    onChanged: roleLocked ? null : (v) => setState(() => _role = v!),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Adding…' : (editing ? 'Save changes' : 'Add person')),
                  ),
                  if (!editing) ...[
                    const SizedBox(height: Gap.sm),
                    Text(
                      'They get an email invitation to join and choose their own password.',
                      style: Type.micro,
                    ),
                  ],
                  if (editing && !isOwner && !isMe) ...[
                    const SizedBox(height: Gap.md),
                    OutlinedButton(
                      onPressed: () => _toggleActive(existing),
                      child: Text(existing.active ? 'Deactivate' : 'Reactivate'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
