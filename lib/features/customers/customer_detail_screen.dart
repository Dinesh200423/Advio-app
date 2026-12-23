import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/enums.dart';
import '../../domain/tax.dart';
import '../../ui/contact_buttons.dart';
import '../../ui/format.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';

class CustomerDetailScreen extends ConsumerStatefulWidget {
  const CustomerDetailScreen({super.key, required this.customerId});
  final String customerId;
  @override
  ConsumerState<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends ConsumerState<CustomerDetailScreen> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _addNote() {
    final text = _note.text.trim();
    if (text.isEmpty) return;
    ref
        .read(customersProvider.notifier)
        .logNote(widget.customerId, text, ref.read(currentMemberProvider).id);
    _note.clear();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.customerId;
    final customer = ref.watch(
      customersProvider.select((l) => l.where((c) => c.id == id).firstOrNull),
    );
    if (customer == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(Gap.lg),
          child: EmptyNote(title: 'Customer not found', body: 'It may have been removed.'),
        ),
      );
    }

    final now = ref.watch(nowProvider);
    final currency = ref.watch(businessProvider).currency;
    final members = ref.watch(membersProvider);
    final leads = ref.watch(leadsProvider).where((l) => l.customerId == id).toList();
    final projects = ref.watch(projectsProvider).where((p) => p.customerId == id).toList();
    final tasks = ref
        .watch(tasksProvider)
        .where((t) => t.customerId == id && t.status != TaskStatus.completed)
        .toList();
    final quotations = ref.watch(quotationsProvider).where((q) => q.customerId == id).toList();
    final invoices = ref
        .watch(invoiceViewsProvider)
        .where((v) => v.invoice.customerId == id)
        .toList();

    final billed = invoices
        .where((v) => v.status != InvoiceStatus.draft && v.status != InvoiceStatus.cancelled)
        .fold(0.0, (s, v) => s + v.total);
    final owed = invoices.where((v) => v.isOwed).fold(0.0, (s, v) => s + v.balance);
    String who(String id) =>
        members.where((m) => m.id == id).map((m) => m.firstName).firstOrNull ?? 'Someone';

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => context.push('/customers/$id/edit'),
            child: const Text('Edit'),
          ),
          const SizedBox(width: Gap.sm),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(customer.displayName, style: Type.title),
                if (customer.company.isNotEmpty)
                  Text(customer.name, style: Type.small.copyWith(fontSize: 15)),
                if (customer.archived) ...[
                  const SizedBox(height: Gap.sm),
                  const StatusLabel('Archived'),
                ],
                const SizedBox(height: Gap.md),
                Row(
                  children: [
                    Expanded(child: Figure(money(owed, currency), 'Owed to you')),
                    const SizedBox(width: 12),
                    Expanded(child: Figure(money(billed, currency), 'Invoiced so far')),
                  ],
                ),
                const SizedBox(height: Gap.sm),
                ContactButtons(phone: customer.phone, email: customer.email),
                const SectionHeader('Details'),
                FactRow('Phone', Text(customer.phone.isEmpty ? 'Not added' : customer.phone)),
                FactRow('Email', Text(customer.email.isEmpty ? 'Not added' : customer.email)),
                FactRow('Address', Text(customer.address.isEmpty ? 'Not added' : customer.address)),
                FactRow(
                  taxIdName(ref.watch(businessProvider).taxLabel),
                  Text(customer.taxId.isEmpty ? 'Not added' : customer.taxId),
                ),
                if (customer.stateCode.isNotEmpty)
                  FactRow('State', Text(stateLabel(customer.stateCode))),
                FactRow('Customer since', Text(shortDate(customer.createdAt, now)), last: true),
                if (customer.notes.isNotEmpty) ...[
                  const SectionHeader('Notes'),
                  Text(customer.notes, style: Type.body),
                ],
                if (leads.isNotEmpty) ...[
                  const SectionHeader('Lead'),
                  for (final l in leads)
                    RuledRow(
                      title: l.displayName,
                      subtitle: 'Came from ${l.source.label}',
                      last: true,
                      onTap: () => context.push('/leads/${l.id}'),
                    ),
                ],
                ...[
                  SectionHeader(
                    'Projects',
                    action: 'New project',
                    onAction: () => context.push('/work/projects/new?customerId=$id'),
                  ),
                  if (projects.isEmpty) const Text('No projects yet.', style: Type.small),
                  for (var i = 0; i < projects.length; i++)
                    RuledRow(
                      title: projects[i].name,
                      trailing: StatusLabel(
                        projects[i].status.label,
                        color: projectStatusColor(projects[i].status),
                      ),
                      onTap: () => context.push('/work/projects/${projects[i].id}'),
                      last: i == projects.length - 1,
                    ),
                ],
                if (tasks.isNotEmpty) ...[
                  const SectionHeader('Open tasks'),
                  for (var i = 0; i < tasks.length; i++)
                    RuledRow(
                      title: tasks[i].title,
                      subtitle: tasks[i].due == null
                          ? null
                          : 'Due ${relativeDay(tasks[i].due!, now).toLowerCase()}',
                      onTap: () => context.push('/work/tasks/${tasks[i].id}'),
                      last: i == tasks.length - 1,
                    ),
                ],
                ...[
                  SectionHeader(
                    'Quotations',
                    action: 'New quotation',
                    onAction: () => context.push('/billing/quotations/new?customerId=$id'),
                  ),
                  if (quotations.isEmpty) const Text('No quotations yet.', style: Type.small),
                  for (var i = 0; i < quotations.length; i++)
                    RuledRow(
                      title: quotations[i].number,
                      subtitle: shortDate(quotations[i].date, now),
                      trailing: StatusLabel(
                        quotations[i].effectiveStatus(now).label,
                        color: quotationStatusColor(quotations[i].effectiveStatus(now)),
                      ),
                      trailingNote: money(quotations[i].totals.total, currency),
                      onTap: () => context.push('/billing/quotations/${quotations[i].id}'),
                      last: i == quotations.length - 1,
                    ),
                ],
                ...[
                  SectionHeader(
                    'Invoices',
                    action: 'New invoice',
                    onAction: () => context.push('/billing/invoices/new?customerId=$id'),
                  ),
                  if (invoices.isEmpty) const Text('No invoices yet.', style: Type.small),
                  for (var i = 0; i < invoices.length; i++)
                    RuledRow(
                      title: invoices[i].invoice.number,
                      subtitle: 'Due ${shortDate(invoices[i].invoice.dueDate, now)}',
                      trailing: StatusLabel(
                        invoices[i].status.label,
                        color: invoiceStatusColor(invoices[i].status),
                      ),
                      trailingNote: money(invoices[i].total, currency),
                      onTap: () => context.push('/billing/invoices/${invoices[i].invoice.id}'),
                      last: i == invoices.length - 1,
                    ),
                ],
                const SectionHeader('Communication'),
                TextField(
                  controller: _note,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Log a call, message or meeting',
                    suffixIcon: TextButton(onPressed: _addNote, child: const Text('Add')),
                  ),
                  onSubmitted: (_) => _addNote(),
                ),
                const SizedBox(height: Gap.sm),
                if (customer.history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: Gap.md),
                    child: Text('Nothing logged yet.', style: Type.small),
                  )
                else
                  for (var i = 0; i < customer.history.length; i++)
                    RuledRow(
                      title: customer.history[i].text,
                      subtitle:
                          '${who(customer.history[i].byId)} · ${relativeDay(customer.history[i].at, now)}',
                      last: i == customer.history.length - 1,
                    ),
                const SizedBox(height: Gap.lg),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      ref
                          .read(customersProvider.notifier)
                          .update(customer.copyWith(archived: !customer.archived));
                      if (!customer.archived) context.pop();
                    },
                    child: Text(customer.archived ? 'Restore customer' : 'Archive customer'),
                  ),
                ),
                if (!customer.archived)
                  const Padding(
                    padding: EdgeInsets.only(top: Gap.sm),
                    child: Text(
                      'Archiving hides the customer from lists. Their quotations, invoices and history are kept.',
                      style: Type.micro,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
