import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities.dart';
import '../domain/enums.dart';
import 'collections.dart';
import 'session.dart';

/// An invoice together with what has been paid on it and the status that follows from that.
class InvoiceView {
  const InvoiceView({required this.invoice, required this.paid, required this.status});
  final Invoice invoice;
  final double paid;
  final InvoiceStatus status;

  double get total => invoice.totals.total;
  double get balance => (total - paid).clamp(0, double.infinity);

  /// Money still expected: issued invoices that are not fully paid.
  bool get isOwed =>
      status == InvoiceStatus.issued ||
      status == InvoiceStatus.partiallyPaid ||
      status == InvoiceStatus.overdue;
}

final invoiceViewsProvider = Provider<List<InvoiceView>>((ref) {
  final now = ref.watch(nowProvider);
  final payments = ref.watch(paymentsProvider);
  return [
    for (final i in ref.watch(invoicesProvider))
      () {
        final paid = payments.where((p) => p.invoiceId == i.id).fold(0.0, (s, p) => s + p.amount);
        return InvoiceView(invoice: i, paid: paid, status: i.effectiveStatus(paid, now));
      }(),
  ];
});

/// What each customer still owes, by customer id.
final customerBalancesProvider = Provider<Map<String, double>>((ref) {
  final balances = <String, double>{};
  for (final v in ref.watch(invoiceViewsProvider)) {
    if (v.isOwed) {
      balances.update(v.invoice.customerId, (b) => b + v.balance, ifAbsent: () => v.balance);
    }
  }
  return balances;
});
