import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/permissions.dart';
import '../../ui/widgets.dart';
import 'csv.dart';
import 'import_logic.dart';

/// A file chosen for import: its name and its text.
class PickedFile {
  const PickedFile(this.name, this.text);
  final String name;
  final String text;
}

/// Opens the phone's file chooser. Replaced in tests.
final csvPickerProvider = Provider<Future<PickedFile?> Function()>(
  (_) => () async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return PickedFile(file.name, utf8.decode(bytes, allowMalformed: true));
  },
);

/// Brings customers or leads in from a spreadsheet saved as CSV.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});
  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  ImportTarget _target = ImportTarget.customers;
  String? _fileName;
  List<String> _headers = const [];
  List<List<String>> _rows = const [];
  List<ImportField?> _mapping = const [];
  String? _error;
  ImportPlan? _done;

  Future<void> _choose() async {
    setState(() => _error = null);
    try {
      final file = await ref.read(csvPickerProvider)();
      if (file == null) return;
      final table = parseCsv(file.text);
      if (table.length < 2) {
        setState(() {
          _error = 'That file has no rows to import. The first row should be the column headings.';
        });
        return;
      }
      setState(() {
        _fileName = file.name;
        _headers = table.first;
        _rows = table.sublist(1);
        _mapping = guessMapping(_headers, _target);
        _done = null;
      });
    } catch (_) {
      setState(() => _error = 'Could not read that file. Save it as CSV and try again.');
    }
  }

  ImportPlan? _plan() {
    if (_rows.isEmpty ||
        !_mapping.contains(ImportField.name) && !_mapping.contains(ImportField.company)) {
      return null;
    }
    return planImport(
      rows: _rows,
      mapping: _mapping,
      target: _target,
      existingLeads: ref.read(leadsProvider),
      existingCustomers: ref.read(customersProvider),
      now: ref.read(nowProvider),
      ownerId: ref.read(currentMemberProvider).id,
    );
  }

  void _run(ImportPlan plan) {
    final customers = ref.read(customersProvider.notifier);
    final leads = ref.read(leadsProvider.notifier);
    for (final c in plan.customers.reversed) {
      customers.add(c);
    }
    for (final l in plan.leads.reversed) {
      leads.add(l);
    }
    setState(() => _done = plan);
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentMemberProvider).role;
    if (!role.canSeeMoney) {
      return Scaffold(
        appBar: AppBar(title: const Text('Import')),
        body: const SafeArea(
          child: Frame(
            child: Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: EmptyNote(
                title: 'Import is for managers, admins and the owner',
                body: 'Ask your owner to bring in your contacts.',
              ),
            ),
          ),
        ),
      );
    }
    final plan = _done == null && _fileName != null ? _plan() : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Import from a file')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [if (_done != null) ..._finished(context, _done!) else ..._steps(plan)],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _finished(BuildContext context, ImportPlan done) => [
    const Text('Import finished', style: Type.title),
    const SizedBox(height: Gap.sm),
    Text(
      '${done.ready} ${_target.label.toLowerCase()} added.'
      '${done.skipped.isEmpty ? '' : ' ${done.skipped.length} rows were left out.'}',
      style: Type.body,
    ),
    const SizedBox(height: Gap.lg),
    FilledButton(
      onPressed: () => context.go(_target == ImportTarget.customers ? '/customers' : '/leads'),
      child: Text('View ${_target.label.toLowerCase()}'),
    ),
    const SizedBox(height: Gap.sm),
    OutlinedButton(
      onPressed: () => setState(() {
        _done = null;
        _fileName = null;
        _rows = const [];
      }),
      child: const Text('Import another file'),
    ),
  ];

  List<Widget> _steps(ImportPlan? plan) => [
    const Text('What are you bringing in?', style: Type.heading),
    const SizedBox(height: Gap.sm),
    SegmentedButton<ImportTarget>(
      segments: [
        for (final t in ImportTarget.values) ButtonSegment(value: t, label: Text(t.label)),
      ],
      selected: {_target},
      onSelectionChanged: (s) => setState(() {
        _target = s.first;
        if (_headers.isNotEmpty) _mapping = guessMapping(_headers, _target);
      }),
    ),
    const SizedBox(height: Gap.lg),
    const Text(
      'In Excel or Google Sheets choose File, Save as, CSV. Put the column headings in the first row.',
      style: Type.small,
    ),
    const SizedBox(height: Gap.sm),
    OutlinedButton(
      onPressed: _choose,
      child: Text(_fileName == null ? 'Choose a CSV file' : 'Choose a different file'),
    ),
    if (_error != null)
      Padding(
        padding: const EdgeInsets.only(top: Gap.sm),
        child: Text(_error!, style: Type.small.copyWith(color: Palette.clay)),
      ),
    if (_fileName != null) ...[
      const SectionHeader('Match your columns'),
      Text('$_fileName has ${_rows.length} rows.', style: Type.small),
      const SizedBox(height: Gap.sm),
      for (var i = 0; i < _headers.length; i++) ...[
        DropdownButtonFormField<ImportField?>(
          key: ValueKey('${_target.name}-$i-${_mapping[i]}'),
          isExpanded: true,
          initialValue: _mapping[i],
          decoration: InputDecoration(
            labelText: _headers[i].isEmpty ? 'Column ${i + 1}' : _headers[i],
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text('Do not import')),
            for (final f in fieldsFor(_target)) DropdownMenuItem(value: f, child: Text(f.label)),
          ],
          onChanged: (f) => setState(() {
            if (f != null) {
              for (var j = 0; j < _mapping.length; j++) {
                if (_mapping[j] == f) _mapping = [..._mapping]..[j] = null;
              }
            }
            _mapping = [..._mapping]..[i] = f;
          }),
        ),
        const SizedBox(height: Gap.sm),
      ],
      if (plan == null)
        const Padding(
          padding: EdgeInsets.only(top: Gap.sm),
          child: Text('Choose which column holds the name to continue.', style: Type.small),
        )
      else ...[
        const SectionHeader('Ready to import'),
        Text(
          '${plan.ready} ${_target.label.toLowerCase()} will be added. '
          '${plan.skipped.length} rows will be left out.',
          style: Type.body,
        ),
        if (plan.skipped.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          for (final s in plan.skipped.take(8))
            Text('Row ${s.rowNumber}: ${s.reason}', style: Type.micro),
          if (plan.skipped.length > 8)
            Text('and ${plan.skipped.length - 8} more.', style: Type.micro),
        ],
        const SizedBox(height: Gap.lg),
        FilledButton(
          onPressed: plan.ready == 0 ? null : () => _run(plan),
          child: Text('Import ${plan.ready} ${_target.label.toLowerCase()}'),
        ),
      ],
    ],
  ];
}
