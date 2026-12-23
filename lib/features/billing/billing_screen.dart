import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/lookup.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key, this.showInvoices = false});
  final bool showInvoices;
  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  late bool _invoices = widget.showInvoices;
  QuotationStatus? _quoteFilter;
  InvoiceStatus? _invoiceFilter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(currentMemberProvider).role.canSeeMoney) {
      return const SafeArea(
        child: Frame(
          child: Padding(
            padding: EdgeInsets.all(Gap.lg),
            child: EmptyNote(
              title: 'Billing is for managers, admins and the owner',
              body: 'Quotations, invoices and payments are hidden from staff accounts.',
            ),
          ),
        ),
      );
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xl),
        child: Frame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: Gap.sm),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Billing', style: Type.title),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      onPressed: () => context.push(
                        _invoices ? '/billing/invoices/new' : '/billing/quotations/new',
                      ),
                      child: Text(_invoices ? 'New invoice' : 'New quotation'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.md),
              FilterChips<bool>(
                options: const [(false, 'Quotations'), (true, 'Invoices')],
                selected: _invoices,
                onSelected: (v) => setState(() => _invoices = v),
              ),
              const SizedBox(height: Gap.md),
              if (_invoices) ..._invoiceList(context) else ..._quotations(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _quotations(BuildContext context) {
    final all = ref.watch(quotationsProvider);
    final customers = ref.watch(customersProvider);
    final currency = ref.watch(businessProvider).currency;
    final now = ref.watch(nowProvider);

    bool matches(Quotation q) {
      if (_quoteFilter != null && q.effectiveStatus(now) != _quoteFilter) return false;
      final text = _query.trim().toLowerCase();
      if (text.isEmpty) return true;
      return q.number.toLowerCase().contains(text) ||
          (customers.nameOf(q.customerId) ?? '').toLowerCase().contains(text);
    }

    final visible = all.where(matches).toList()..sort((a, b) => b.date.compareTo(a.date));
    final open = all
        .where((q) => q.effectiveStatus(now) == QuotationStatus.sent)
        .fold(0.0, (s, q) => s + q.totals.total);

    return [
      Text(
        all.isEmpty
            ? 'Quotes you send will be tracked here until they are accepted.'
            : '${money(open, currency)} waiting on a reply',
        style: Type.small,
      ),
      const SizedBox(height: Gap.md),
      TextField(
        decoration: const InputDecoration(hintText: 'Search by number or customer'),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: Gap.md),
      FilterChips<QuotationStatus?>(
        options: [(null, 'All'), for (final s in QuotationStatus.values) (s, s.label)],
        selected: _quoteFilter,
        countOf: (s) =>
            s == null ? all.length : all.where((q) => q.effectiveStatus(now) == s).length,
        onSelected: (v) => setState(() => _quoteFilter = v),
      ),
      const SizedBox(height: Gap.sm),
      if (visible.isEmpty)
        all.isEmpty
            ? EmptyNote(
                title: 'No quotations yet',
                body: 'Price the work for a customer, send it, and track whether they accept.',
                action: 'Create your first quotation',
                onAction: () => context.push('/billing/quotations/new'),
              )
            : const EmptyNote(title: 'No quotations match', body: 'Try another search or filter.')
      else
        for (var i = 0; i < visible.length; i++)
          RuledRow(
            title:
                '${visible[i].number} · ${customers.nameOf(visible[i].customerId) ?? 'Unknown customer'}',
            subtitle: 'Valid until ${shortDate(visible[i].validUntil, now)}',
            trailing: StatusLabel(
              visible[i].effectiveStatus(now).label,
              color: quotationStatusColor(visible[i].effectiveStatus(now)),
            ),
            trailingNote: money(visible[i].totals.total, currency),
            onTap: () => context.push('/billing/quotations/${visible[i].id}'),
            last: i == visible.length - 1,
          ),
    ];
  }

  List<Widget> _invoiceList(BuildContext context) {
    final views = ref.watch(invoiceViewsProvider);
    final customers = ref.watch(customersProvider);
    final currency = ref.watch(businessProvider).currency;
    final now = ref.watch(nowProvider);

    bool matches(InvoiceView v) {
      if (_invoiceFilter != null && v.status != _invoiceFilter) return false;
      final text = _query.trim().toLowerCase();
      if (text.isEmpty) return true;
      return v.invoice.number.toLowerCase().contains(text) ||
          (customers.nameOf(v.invoice.customerId) ?? '').toLowerCase().contains(text);
    }

    final visible = views.where(matches).toList()
      ..sort((a, b) => b.invoice.issueDate.compareTo(a.invoice.issueDate));
    final owed = views.where((v) => v.isOwed).fold(0.0, (s, v) => s + v.balance);
    final overdue = views
        .where((v) => v.status == InvoiceStatus.overdue)
        .fold(0.0, (s, v) => s + v.balance);

    return [
      Text(
        views.isEmpty
            ? 'Invoices you issue and the payments against them are tracked here.'
            : '${money(owed, currency)} outstanding${overdue > 0 ? ' · ${money(overdue, currency)} overdue' : ''}',
        style: Type.small.copyWith(color: overdue > 0 ? Palette.clay : Palette.graphite),
      ),
      const SizedBox(height: Gap.md),
      TextField(
        decoration: const InputDecoration(hintText: 'Search by number or customer'),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: Gap.md),
      FilterChips<InvoiceStatus?>(
        options: [(null, 'All'), for (final s in InvoiceStatus.values) (s, s.label)],
        selected: _invoiceFilter,
        countOf: (s) => s == null ? views.length : views.where((v) => v.status == s).length,
        onSelected: (v) => setState(() => _invoiceFilter = v),
      ),
      const SizedBox(height: Gap.sm),
      if (visible.isEmpty)
        views.isEmpty
            ? EmptyNote(
                title: 'No invoices yet',
                body: 'Bill a customer for finished work, or turn an accepted quotation into an invoice.',
                action: 'Create your first invoice',
                onAction: () => context.push('/billing/invoices/new'),
              )
            : const EmptyNote(title: 'No invoices match', body: 'Try another search or filter.')
      else
        for (var i = 0; i < visible.length; i++)
          RuledRow(
            title:
                '${visible[i].invoice.number} · ${customers.nameOf(visible[i].invoice.customerId) ?? 'Unknown customer'}',
            subtitle: 'Due ${shortDate(visible[i].invoice.dueDate, now)}',
            trailing: StatusLabel(
              visible[i].status.label,
              color: invoiceStatusColor(visible[i].status),
            ),
            trailingNote:
                visible[i].status == InvoiceStatus.partiallyPaid ||
                    visible[i].status == InvoiceStatus.overdue && visible[i].paid > 0
                ? '${money(visible[i].balance, currency)} left'
                : money(visible[i].total, currency),
            onTap: () => context.push('/billing/invoices/${visible[i].invoice.id}'),
            last: i == visible.length - 1,
          ),
    ];
  }
}
