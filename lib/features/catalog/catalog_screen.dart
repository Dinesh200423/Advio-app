import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/ids.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/permissions.dart';
import '../../domain/tax.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../auth/auth_layout.dart' show requiredField;

String _rateLine(CatalogItem i, String currency) => [
  i.unit.isEmpty ? money(i.rate, currency) : '${money(i.rate, currency)} / ${i.unit}',
  if (i.hsn.isNotEmpty) 'HSN/SAC ${i.hsn}',
  if (i.taxRate != null)
    '${i.taxRate!.toStringAsFixed(i.taxRate! == i.taxRate!.roundToDouble() ? 0 : 2)}%',
].join('  ·  ');

/// The things the business sells, kept once and picked onto quotations and invoices.
class CatalogScreen extends ConsumerWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentMemberProvider).role;
    if (!role.canSeeMoney) {
      return Scaffold(
        appBar: AppBar(title: const Text('Item catalogue')),
        body: const SafeArea(
          child: Frame(
            child: Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: EmptyNote(
                title: 'The catalogue is for managers, admins and the owner',
                body: 'It holds your prices. Ask your owner if something needs adding.',
              ),
            ),
          ),
        ),
      );
    }
    final currency = ref.watch(businessProvider).currency;
    final all = ref.watch(catalogProvider);
    final active = all.where((i) => !i.archived).toList();
    final archived = all.where((i) => i.archived).toList();
    Widget row(CatalogItem i) => RuledRow(
      title: i.name,
      subtitle: _rateLine(i, currency),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => context.push('/catalog/${i.id}'),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Item catalogue'),
        actions: [
          TextButton(onPressed: () => context.push('/catalog/new'), child: const Text('Add item')),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (all.isEmpty)
                  EmptyNote(
                    title: 'No items yet',
                    body: 'Save what you sell, with its price and HSN or SAC code. Then pick it onto a bill instead of typing it again.',
                    action: 'Add your first item',
                    onAction: () => context.push('/catalog/new'),
                  )
                else ...[
                  for (final i in active) row(i),
                  if (archived.isNotEmpty) ...[
                    const SectionHeader('Archived'),
                    for (final i in archived) row(i),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CatalogFormScreen extends ConsumerStatefulWidget {
  const CatalogFormScreen({super.key, this.itemId});
  final String? itemId;
  @override
  ConsumerState<CatalogFormScreen> createState() => _CatalogFormScreenState();
}

class _CatalogFormScreenState extends ConsumerState<CatalogFormScreen> {
  final _form = GlobalKey<FormState>();
  late final CatalogItem? _existing = widget.itemId == null
      ? null
      : ref.read(catalogProvider.notifier).find(widget.itemId!);
  static String _plain(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  late final _name = TextEditingController(text: _existing?.name);
  late final _description = TextEditingController(text: _existing?.description);
  late final _rate = TextEditingController(text: _plain(_existing?.rate));
  late final _unit = TextEditingController(text: _existing?.unit);
  late final _hsn = TextEditingController(text: _existing?.hsn);
  late final _tax = TextEditingController(text: _plain(_existing?.taxRate));
  late bool _archived = _existing?.archived ?? false;

  @override
  void dispose() {
    for (final c in [_name, _description, _rate, _unit, _hsn, _tax]) {
      c.dispose();
    }
    super.dispose();
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/catalog');

  void _save() {
    if (!_form.currentState!.validate()) return;
    final notifier = ref.read(catalogProvider.notifier);
    final tax = double.tryParse(_tax.text.trim());
    final item = CatalogItem(
      id: _existing?.id ?? newId(),
      name: _name.text.trim(),
      description: _description.text.trim(),
      rate: double.parse(_rate.text.replaceAll(',', '').trim()),
      unit: _unit.text.trim(),
      hsn: _hsn.text.trim(),
      taxRate: tax,
      archived: _archived,
    );
    _existing == null ? notifier.add(item) : notifier.update(item);
    _leave();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this item?'),
        content: const Text(
          'Bills you already made keep their lines. Archive it instead to hide it.',
        ),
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
    ref.read(catalogProvider.notifier).remove(_existing!.id);
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(businessProvider);
    final gst = b.taxLabel.trim().toUpperCase() == 'GST';
    final editing = _existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit item' : 'New item')),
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
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Item name'),
                    validator: (v) => requiredField(v, 'Enter a name for this item.'),
                  ),
                  const SizedBox(height: Gap.md),
                  TextFormField(
                    controller: _description,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _rate,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: 'Price (${b.currency})'),
                          validator: (v) {
                            final n = double.tryParse((v ?? '').replaceAll(',', '').trim());
                            return n == null || n < 0 ? 'Enter the price.' : null;
                          },
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: TextFormField(
                          controller: _unit,
                          decoration: const InputDecoration(
                            labelText: 'Per (optional)',
                            hintText: 'hour, month',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (gst) ...[
                    const SizedBox(height: Gap.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _hsn,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'HSN/SAC (optional)'),
                            validator: validateHsn,
                          ),
                        ),
                        const SizedBox(width: Gap.sm),
                        Expanded(
                          child: TextFormField(
                            controller: _tax,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: 'GST % (optional)',
                              hintText: _plain(b.taxRate),
                            ),
                            validator: (v) {
                              if ((v ?? '').trim().isEmpty) return null;
                              final n = double.tryParse(v!.trim());
                              return n == null || n < 0 || n > 100 ? 'Enter 0 to 100.' : null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (editing) ...[
                    const SizedBox(height: Gap.sm),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _archived,
                      onChanged: (v) => setState(() => _archived = v),
                      title: const Text('Archived'),
                      subtitle: const Text('Hidden when picking items for a bill.'),
                    ),
                  ],
                  const SizedBox(height: Gap.lg),
                  FilledButton(
                    onPressed: _save,
                    child: Text(editing ? 'Save changes' : 'Save item'),
                  ),
                  if (editing) ...[
                    const SizedBox(height: Gap.md),
                    OutlinedButton(onPressed: _delete, child: const Text('Delete item')),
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
