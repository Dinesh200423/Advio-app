import '../../data/alerts.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/lookup.dart';
import '../../data/session.dart';
import '../../domain/enums.dart';
import '../../domain/tax.dart';
import '../../ui/format.dart';
import '../../ui/line_items.dart';
import '../../ui/status.dart';
import '../../ui/widgets.dart';
import 'document_pdf.dart';
import 'pdf_button.dart';

class QuotationDetailScreen extends ConsumerWidget {
  const QuotationDetailScreen({super.key, required this.quotationId});
  final String quotationId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this draft?'),
        content: const Text('Only drafts can be deleted. This cannot be undone.'),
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
    if (yes != true || !context.mounted) return;
    ref.read(quotationsProvider.notifier).remove(quotationId);
    context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(
      quotationsProvider.select((l) => l.where((x) => x.id == quotationId).firstOrNull),
    );
    if (q == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(Gap.lg),
          child: EmptyNote(title: 'Quotation not found', body: 'It may have been deleted.'),
        ),
      );
    }

    final now = ref.watch(nowProvider);
    final business = ref.watch(businessProvider);
    final customer = ref.watch(customersProvider).byId(q.customerId);
    final status = q.effectiveStatus(now);
    final isDraft = q.status == QuotationStatus.draft;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (isDraft)
            TextButton(
              onPressed: () => context.push('/billing/quotations/$quotationId/edit'),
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
                Text(q.number, style: Type.title),
                const SizedBox(height: 2),
                InkWell(
                  onTap: customer == null ? null : () => context.push('/customers/${customer.id}'),
                  child: Text(
                    customer?.displayName ?? 'Unknown customer',
                    style: Type.small.copyWith(fontSize: 15, decoration: TextDecoration.underline),
                  ),
                ),
                const SizedBox(height: Gap.sm),
                StatusLabel(status.label, color: quotationStatusColor(status)),
                const SectionHeader('Details'),
                FactRow('Date', Text(shortDate(q.date, now))),
                FactRow('Valid until', Text(shortDate(q.validUntil, now)), last: true),
                const SectionHeader('Items'),
                for (var i = 0; i < q.items.length; i++)
                  RuledRow(
                    title: q.items[i].description,
                    subtitle: itemSubtitle(q.items[i], business.currency),
                    trailing: Text(money(q.items[i].amount, business.currency), style: Type.figure),
                    last: i == q.items.length - 1,
                  ),
                const SizedBox(height: Gap.md),
                TotalsBlock(
                  totals: q.totals,
                  currency: business.currency,
                  taxLabel: business.taxLabel,
                  mode: taxModeFor(
                    taxLabel: business.taxLabel,
                    businessState: business.stateCode,
                    placeOfSupply: q.placeOfSupply,
                  ),
                ),
                if (q.placeOfSupply.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.xs),
                    child: Text(
                      'Place of supply: ${stateLabel(q.placeOfSupply)}',
                      style: Type.micro,
                    ),
                  ),
                if (q.terms.isNotEmpty) ...[
                  const SectionHeader('Terms'),
                  Text(q.terms, style: Type.small),
                ],
                const SizedBox(height: Gap.lg),
                ..._actions(context, ref, q.status, status),
                if (customer != null)
                  DownloadPdfButton(
                    data: () => DocumentData(
                      title: 'Quotation',
                      number: q.number,
                      business: business,
                      customer: customer,
                      dates: [
                        ('Date', shortDate(q.date, now)),
                        ('Valid until', shortDate(q.validUntil, now)),
                      ],
                      items: q.items,
                      totals: q.totals,
                      terms: q.terms,
                      placeOfSupply: q.placeOfSupply,
                    ),
                  ),
                if (isDraft)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => _delete(context, ref),
                      child: const Text('Delete draft'),
                    ),
                  ),
                if (!isDraft)
                  const Padding(
                    padding: EdgeInsets.only(top: Gap.sm),
                    child: Text(
                      'A quotation that has been sent can no longer be edited, so what the customer saw stays on record.',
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

  List<Widget> _actions(
    BuildContext context,
    WidgetRef ref,
    QuotationStatus stored,
    QuotationStatus shown,
  ) {
    final notifier = ref.read(quotationsProvider.notifier);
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

    void decide(QuotationStatus status) {
      notifier.setStatus(quotationId, status);
      final updated = notifier.find(quotationId);
      if (updated == null) return;
      final name = ref.read(customersProvider).nameOf(updated.customerId) ?? 'A customer';
      ref.read(alertsProvider).quotationDecided(updated, name);
    }

    switch (stored) {
      case QuotationStatus.draft:
        return [
          filled('Mark as sent', () => notifier.setStatus(quotationId, QuotationStatus.sent)),
        ];
      case QuotationStatus.sent:
      case QuotationStatus.expired:
        return [
          filled('Mark as accepted', () => decide(QuotationStatus.accepted)),
          outlined('Mark as rejected', () => decide(QuotationStatus.rejected)),
        ];
      case QuotationStatus.accepted:
        return [
          filled(
            'Create invoice',
            () => context.push('/billing/invoices/new?quotationId=$quotationId'),
          ),
        ];
      case QuotationStatus.rejected:
        return [
          outlined(
            'Move back to draft',
            () => notifier.setStatus(quotationId, QuotationStatus.draft),
          ),
        ];
    }
  }
}
