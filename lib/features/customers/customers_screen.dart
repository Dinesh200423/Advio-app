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

const _pageSize = 20;

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});
  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  bool _archived = false;
  String _query = '';
  int _shown = _pageSize;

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

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xl),
        child: Frame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: Gap.sm),
              Row(
                children: [
                  const Expanded(child: Text('Customers', style: Type.title)),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                    ),
                    onPressed: () => context.push('/customers/new'),
                    child: const Text('Add customer'),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                active == 0
                    ? 'People and businesses you work for will appear here.'
                    : '${plural(active, 'customer')} · ${money(owed, currency)} owed to you',
                style: Type.small,
              ),
              const SizedBox(height: Gap.md),
              TextField(
                decoration: const InputDecoration(hintText: 'Search customers'),
                onChanged: (v) => setState(() {
                  _query = v;
                  _shown = _pageSize;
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
                    _shown = _pageSize;
                  }),
                ),
              ],
              const SizedBox(height: Gap.sm),
              if (visible.isEmpty)
                all.isEmpty
                    ? EmptyNote(
                        title: 'No customers yet',
                        body: 'Add a customer, or convert a lead once they say yes. Quotations, invoices and projects hang off a customer.',
                        action: 'Add your first customer',
                        onAction: () => context.push('/customers/new'),
                      )
                    : const EmptyNote(title: 'No customers match', body: 'Try a different search.')
              else ...[
                for (var i = 0; i < visible.length && i < _shown; i++)
                  _CustomerRow(
                    customer: visible[i],
                    balance: balances[visible[i].id] ?? 0,
                    currency: currency,
                    last: i == visible.length - 1 || i == _shown - 1,
                  ),
                if (visible.length > _shown)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.sm),
                    child: Center(
                      child: TextButton(
                        onPressed: () => setState(() => _shown += _pageSize),
                        child: Text('Show more (${visible.length - _shown} left)'),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({
    required this.customer,
    required this.balance,
    required this.currency,
    required this.last,
  });
  final Customer customer;
  final double balance;
  final String currency;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final contact = [
      if (customer.company.isNotEmpty) customer.name,
      if (customer.phone.isNotEmpty) customer.phone else customer.email,
    ].where((v) => v.isNotEmpty).join(' · ');
    return RuledRow(
      title: customer.displayName,
      subtitle: contact.isEmpty ? null : contact,
      trailing: balance > 0 ? Text(money(balance, currency), style: Type.figure) : null,
      trailingNote: balance > 0 ? 'owed' : null,
      onTap: () => context.push('/customers/${customer.id}'),
      last: last,
    );
  }
}
