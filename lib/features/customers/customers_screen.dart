import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});
  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  bool _archived = false;
  String _query = '';

  bool _matches(Customer c) {
    if (c.archived != _archived) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [c.name, c.company, c.phone, c.email].any((v) => v.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(customersProvider);
    final balances = ref.watch(customerBalancesProvider);
    final currency = ref.watch(businessProvider).currency;
    final active = all.where((c) => !c.archived).length;
    final archived = all.length - active;
    final visible = all.where(_matches).toList()
      ..sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    final owed = balances.values.fold(0.0, (s, b) => s + b);

    return PageScroll(
      onRefresh: ref.read(refreshAllProvider),
      top: Gap.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageSummary(
            figure: active == 0 ? null : money(owed, currency),
            label: active == 0
                ? 'People and businesses you work for will appear here.'
                : 'owed to you, ${plural(active, 'customer')}',
            action: 'Add customer',
            onAction: () => context.push('/customers/new'),
          ),
          const SizedBox(height: Gap.md),
          TextField(
            decoration: searchDecoration('Search customers'),
            onChanged: (v) => setState(() {
              _query = v;
            }),
          ),
          if (archived > 0) ...[
            const SizedBox(height: Gap.md),
            FilterChips<bool>(
              options: const [(false, 'Active'), (true, 'Archived')],
              selected: _archived,
              countOf: (v) => v ? archived : active,
              onSelected: (v) => setState(() {
                _archived = v;
              }),
            ),
          ],
          const SizedBox(height: Gap.md),
          if (visible.isEmpty)
            all.isEmpty
                ? EmptyNote(
                    title: 'No customers yet',
                    body: 'Add a customer, or convert a lead once they say yes. Quotations, invoices and projects hang off a customer.',
                    action: 'Add your first customer',
                    onAction: () => context.push('/customers/new'),
                  )
                : const EmptyNote(title: 'No customers match', body: 'Try a different search.')
          else
            RowList(
              key: ValueKey('$_archived|$_query'),
              count: visible.length,
              builder: (i) => _CustomerRow(
                customer: visible[i],
                balance: balances[visible[i].id] ?? 0,
                currency: currency,
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({required this.customer, required this.balance, required this.currency});
  final Customer customer;
  final double balance;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final contact = [
      if (customer.company.isNotEmpty) customer.name,
      // Kept on one line, so a number is never split in two.
      if (customer.phone.isNotEmpty) customer.phone.replaceAll(' ', '\u00A0') else customer.email,
    ].where((v) => v.isNotEmpty).join(' · ');
    return RuledRow(
      leading: rowAvatar(context, customer.displayName),
      title: customer.displayName,
      subtitle: contact.isEmpty ? null : contact,
      trailing: balance > 0 ? Text(money(balance, currency), style: Type.figure) : null,
      trailingNote: balance > 0 ? 'owed' : null,
      onTap: () => context.push('/customers/${customer.id}'),
    );
  }
}
