import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../data/lookup.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';
import '../../ui/inputs.dart';
import '../../ui/widgets.dart';
import '../reports/report_logic.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});
  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  ReportRange _range = ReportRange.month;
  ExpenseCategory? _category;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentMemberProvider);
    if (!me.role.canSeeMoney) {
      return Scaffold(
        appBar: AppBar(title: const Text('Expenses')),
        body: const SafeArea(
          child: Frame(
            child: Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: EmptyNote(
                title: 'Expenses are for managers, admins and the owner',
                body: 'Ask your owner if you need to record something you paid for.',
              ),
            ),
          ),
        ),
      );
    }

    final now = ref.watch(nowProvider);
    final currency = ref.watch(businessProvider).currency;
    final members = ref.watch(membersProvider);
    final period = Period.of(_range, now);
    final inRange = ref.watch(expensesProvider).where((e) => period.contains(e.date)).toList();
    final shown = inRange.where((e) => _category == null || e.category == _category).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = shown.fold(0.0, (s, e) => s + e.amount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          TextButton(
            onPressed: () => context.push('/expenses/new'),
            child: const Text('Add expense'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilterChips<ReportRange>(
                  options: [for (final r in ReportRange.values) (r, r.label)],
                  selected: _range,
                  onSelected: (r) => setState(() => _range = r),
                ),
                const SizedBox(height: Gap.sm),
                FilterChips<ExpenseCategory?>(
                  options: [
                    (null, 'All categories'),
                    for (final c in ExpenseCategory.values)
                      if (inRange.any((e) => e.category == c)) (c, c.label),
                  ],
                  selected: _category,
                  onSelected: (c) => setState(() => _category = c),
                ),
                const SizedBox(height: Gap.lg),
                Figure(money(total, currency), 'Spent, ${plural(shown.length, 'expense')}'),
                const SizedBox(height: Gap.md),
                if (shown.isEmpty)
                  EmptyNote(
                    title: 'No expenses here',
                    body: 'Record what the business pays for, so reports can show your profit.',
                    action: 'Add expense',
                    onAction: () => context.push('/expenses/new'),
                  )
                else
                  for (var i = 0; i < shown.length; i++)
                    RuledRow(
                      title: shown[i].title,
                      subtitle: [
                        shown[i].category.label,
                        if (shown[i].vendor.isNotEmpty) shown[i].vendor,
                        if (members.firstName(shown[i].byId) case final who?) 'by $who',
                      ].join(' · '),
                      trailing: Text(money(shown[i].amount, currency), style: Type.figure),
                      trailingNote: shortDate(shown[i].date, now),
                      onTap: () => context.push('/expenses/${shown[i].id}'),
                      last: i == shown.length - 1,
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
