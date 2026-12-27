import '../../data/alerts.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/lookup.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/tax.dart';
import '../../domain/enums.dart';
import '../../ui/format.dart';
import '../../ui/line_items.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';
import 'document_pdf.dart';
import 'pdf_button.dart';
import 'send_document.dart';

class InvoiceDetailScreen extends ConsumerWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});
  final String invoiceId;

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
    String action, {
    String back = 'Keep it',
  }) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(back)),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(action)),
        ],
      ),
    );
    return yes == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref
        .watch(invoiceViewsProvider)
        .where((v) => v.invoice.id == invoiceId)
        .firstOrNull;
    if (view == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(Gap.lg),
          child: EmptyNote(title: 'Invoice not found', body: 'It may have been deleted.'),
        ),
      );
    }

    final invoice = view.invoice;
    final now = ref.watch(nowProvider);
    final business = ref.watch(businessProvider);
    final customer = ref.watch(customersProvider).byId(invoice.customerId);
    final quotation = ref.watch(quotationsProvider.notifier).find(invoice.quotationId ?? '');
    final payments = ref.watch(paymentsProvider).where((p) => p.invoiceId == invoiceId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final notifier = ref.read(invoicesProvider.notifier);
    final isDraft = invoice.status == InvoiceStatus.draft;
    final cancelled = invoice.status == InvoiceStatus.cancelled;
    final cur = business.currency;

    Widget filled(String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: onTap, child: Text(label)),
      ),
    );
    Widget outlined(String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(onPressed: onTap, child: Text(label)),
      ),
    );

    DocumentData document() => DocumentData(
      title: 'Invoice',
      number: invoice.number,
      business: business,
      customer: customer!,
      dates: [
        ('Issued', shortDate(invoice.issueDate, now)),
        ('Due', shortDate(invoice.dueDate, now)),
      ],
      items: invoice.items,
      totals: invoice.totals,
      terms: invoice.terms,
      paid: view.paid,
      paymentDetails: business.paymentDetails,
      placeOfSupply: invoice.placeOfSupply,
    );

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (isDraft)
            TextButton(
              onPressed: () => context.push('/billing/invoices/$invoiceId/edit'),
              child: const Text('Edit'),
            ),
          const SizedBox(width: Gap.sm),
        ],
      ),
      body: PageScroll(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(invoice.number, style: Type.title),
            const SizedBox(height: 2),
            InkWell(
              onTap: customer == null ? null : () => context.push('/customers/${customer.id}'),
              child: Text(
                customer?.displayName ?? 'Unknown customer',
                style: Type.small.copyWith(fontSize: 15, color: Palette.link),
              ),
            ),
            const SizedBox(height: Gap.sm),
            StatusLabel(view.status.label, color: invoiceStatusColor(view.status)),
            if (!isDraft && !cancelled) ...[
              const SizedBox(height: Gap.md),
              Row(
                children: [
                  Expanded(child: Figure(money(view.balance, cur), 'Balance due')),
                  const SizedBox(width: 12),
                  Expanded(child: Figure(money(view.paid, cur), 'Paid so far')),
                ],
              ),
            ],
            const SectionHeader('Details'),
            FactCard(
              children: [
                FactRow('Issued', Text(shortDate(invoice.issueDate, now))),
                FactRow(
                  'Due',
                  Text(
                    shortDate(invoice.dueDate, now),
                    style: Type.body.copyWith(
                      color: view.status == InvoiceStatus.overdue ? Palette.clay : Palette.ink,
                    ),
                  ),
                  last: quotation == null,
                ),
                if (quotation != null)
                  FactRow(
                    'Quotation',
                    InkWell(
                      onTap: () => context.push('/billing/quotations/${quotation.id}'),
                      child: Text(quotation.number, style: Type.body.copyWith(color: Palette.link)),
                    ),
                    last: true,
                  ),
              ],
            ),
            const SectionHeader('Items'),
            for (var i = 0; i < invoice.items.length; i++)
              RuledRow(
                title: invoice.items[i].description,
                subtitle: itemSubtitle(invoice.items[i], cur),
                trailing: Text(money(invoice.items[i].amount, cur), style: Type.figure),
                last: i == invoice.items.length - 1,
              ),
            const SizedBox(height: Gap.md),
            TotalsBlock(
              totals: invoice.totals,
              currency: cur,
              taxLabel: business.taxLabel,
              mode: taxModeFor(
                taxLabel: business.taxLabel,
                businessState: business.stateCode,
                placeOfSupply: invoice.placeOfSupply,
              ),
            ),
            if (invoice.placeOfSupply.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Gap.xs),
                child: Text(
                  'Place of supply: ${stateLabel(invoice.placeOfSupply)}',
                  style: Type.micro,
                ),
              ),
            if (payments.isNotEmpty) ...[
              const SectionHeader('Payments'),
              for (var i = 0; i < payments.length; i++)
                _PaymentRow(
                  payment: payments[i],
                  currency: cur,
                  now: now,
                  last: i == payments.length - 1,
                  onRemove: () async {
                    final ok = await _confirm(
                      context,
                      'Remove this payment?',
                      'The balance due goes back up by ${money(payments[i].amount, cur)}.',
                      'Remove',
                    );
                    if (ok) ref.read(paymentsProvider.notifier).remove(payments[i].id);
                  },
                ),
            ],
            if (invoice.terms.isNotEmpty) ...[
              const SectionHeader('Terms'),
              Text(invoice.terms, style: Type.small),
            ],
            const SizedBox(height: Gap.lg),
            if (isDraft)
              filled('Issue invoice', () async {
                final ok = await _confirm(
                  context,
                  'Issue ${invoice.number}?',
                  '${customer?.displayName ?? 'The customer'} will owe ${money(invoice.totals.total, cur)}. '
                      'After this you cannot edit or delete it, only cancel it.',
                  'Issue',
                  back: 'Go back',
                );
                if (!ok || !context.mounted) return;
                notifier.setStatus(invoiceId, InvoiceStatus.issued);
                ref
                    .read(alertsProvider)
                    .invoiceIssued(invoice, customer?.displayName ?? 'A customer');
              }),
            if (view.isOwed)
              filled('Record payment', () => context.push('/billing/invoices/$invoiceId/payment')),
            if (customer != null && !isDraft && !cancelled)
              SendButton(
                label: view.status == InvoiceStatus.overdue
                    ? 'Send a reminder'
                    : 'Send to customer',
                data: document,
                message: () => invoiceMessage(
                  invoice,
                  status: view.status,
                  balance: view.balance,
                  customer: customer,
                  business: business,
                  now: now,
                ),
              ),
            if (customer != null) DownloadPdfButton(data: document),
            const SizedBox(height: Gap.sm),
            if (isDraft)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () async {
                    final ok = await _confirm(
                      context,
                      'Delete this draft?',
                      'Only drafts can be deleted. This cannot be undone.',
                      'Delete',
                    );
                    if (ok && context.mounted) {
                      notifier.remove(invoiceId);
                      context.pop();
                    }
                  },
                  child: const Text('Delete draft'),
                ),
              ),
            if (view.isOwed && view.paid == 0)
              outlined('Cancel invoice', () async {
                final ok = await _confirm(
                  context,
                  'Cancel this invoice?',
                  'It stays on record as cancelled and no payment can be added.',
                  'Cancel invoice',
                );
                if (ok) notifier.setStatus(invoiceId, InvoiceStatus.cancelled);
              }),
            if (!isDraft)
              const Text(
                'An issued invoice can no longer be edited. Cancel it and create a new one if something is wrong.',
                style: Type.micro,
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({
    required this.payment,
    required this.currency,
    required this.now,
    required this.last,
    required this.onRemove,
  });
  final Payment payment;
  final String currency;
  final DateTime now;
  final bool last;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return RuledRow(
      title: money(payment.amount, currency),
      subtitle: [
        shortDate(payment.date, now),
        payment.method.label,
        if (payment.note.isNotEmpty) payment.note,
      ].join(' · '),
      trailing: TextButton(onPressed: onRemove, child: const Text('Remove')),
      last: last,
    );
  }
}
