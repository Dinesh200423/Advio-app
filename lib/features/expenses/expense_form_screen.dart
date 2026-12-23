import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show requiredField;

class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.expenseId});
  final String? expenseId;
  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Expense? _existing = widget.expenseId == null
      ? null
      : ref.read(expensesProvider.notifier).find(widget.expenseId!);
  late final _title = TextEditingController(text: _existing?.title);
  late final _amount = TextEditingController(
    text: _existing == null
        ? ''
        : (_existing.amount == _existing.amount.roundToDouble()
              ? _existing.amount.toStringAsFixed(0)
              : _existing.amount.toStringAsFixed(2)),
  );
  late final _vendor = TextEditingController(text: _existing?.vendor);
  late final _note = TextEditingController(text: _existing?.note);
  late DateTime _date = _existing?.date ?? ref.read(nowProvider);
  late ExpenseCategory _category = _existing?.category ?? ExpenseCategory.other;
  late String? _projectId = _existing?.projectId;

  @override
  void dispose() {
    for (final c in [_title, _amount, _vendor, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final notifier = ref.read(expensesProvider.notifier);
    final amount = double.parse(_amount.text.replaceAll(',', '').trim());
    if (_existing == null) {
      notifier.add(
        Expense(
          id: newId(),
          title: _title.text.trim(),
          amount: amount,
          date: _date,
          category: _category,
          vendor: _vendor.text.trim(),
          note: _note.text.trim(),
          projectId: _projectId,
          byId: ref.read(currentMemberProvider).id,
        ),
      );
    } else {
      notifier.update(
        _existing.copyWith(
          title: _title.text.trim(),
          amount: amount,
          date: _date,
          category: _category,
          vendor: _vendor.text.trim(),
          note: _note.text.trim(),
          projectId: _projectId,
          clearProject: _projectId == null,
        ),
      );
    }
    _leave();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this expense?'),
        content: const Text('It will no longer count in your profit.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    ref.read(expensesProvider.notifier).remove(_existing!.id);
    _leave();
  }

  /// Back to where the person came from, or to More when the page was opened directly.
  void _leave() => context.canPop() ? context.pop() : context.go('/more');

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(businessProvider).currency;
    final projects = ref.watch(projectsProvider);
    final editing = _existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit expense' : 'New expense')),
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
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'What was it for'),
                    validator: (v) => requiredField(v, 'Enter what this expense was for.'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Amount ($currency)'),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '').trim());
                      return n == null || n <= 0 ? 'Enter the amount paid.' : null;
                    },
                  ),
                  const SizedBox(height: Gap.md),
                  DateField(
                    label: 'Paid on',
                    value: _date,
                    clearable: false,
                    lastDate: ref.read(nowProvider),
                    onChanged: (d) => setState(() => _date = d!),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<ExpenseCategory>(
                    isExpanded: true,
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in ExpenseCategory.values)
                        DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                    onChanged: (v) => setState(() => _category = v!),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _vendor,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Paid to (optional)'),
                  ),
                  const SizedBox(height: Gap.md),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _projectId,
                    decoration: const InputDecoration(labelText: 'Project (optional)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Not tied to a project')),
                      for (final p in projects) DropdownMenuItem(value: p.id, child: Text(p.name)),
                    ],
                    onChanged: (v) => setState(() => _projectId = v),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _note,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _save,
                    child: Text(editing ? 'Save changes' : 'Save expense'),
                  ),
                  if (editing) ...[
                    const SizedBox(height: Gap.md),
                    OutlinedButton(onPressed: _delete, child: const Text('Delete expense')),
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
