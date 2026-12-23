import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'dashboard_data.dart';

/// One of the round buttons under the balance card.
class _Shortcut {
  const _Shortcut(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dashboardProvider);
    final member = ref.watch(currentMemberProvider);
    final business = ref.watch(businessProvider);
    final now = ref.watch(nowProvider);
    final subscription = ref.watch(subscriptionProvider);
    final unread = ref.watch(unreadAlertsProvider);
    final currency = business.currency;
    final role = member.role;
    final shortcuts = [
      const _Shortcut('Add lead', Icons.person_add_alt_1_outlined, '/leads/new'),
      const _Shortcut('Add task', Icons.task_alt_outlined, '/work/tasks/new'),
      if (role.canSeeMoney)
        const _Shortcut('Invoice', Icons.receipt_long_outlined, '/billing/invoices/new')
      else
        const _Shortcut('Project', Icons.create_new_folder_outlined, '/work/projects/new'),
      if (role.canSeeReports) const _Shortcut('Reports', Icons.bar_chart_rounded, '/reports'),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Header(
            greeting: _greeting(now, member.firstName),
            date: DateFormat('EEEE, d MMMM').format(now),
            business: business.name,
            unread: unread,
            hero: _BalanceCard(data: data, currency: currency),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0),
            child: Frame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [for (final s in shortcuts) _ShortcutButton(shortcut: s)],
                  ),
                  const SizedBox(height: Gap.lg),
                  if (subscription.state == SubscriptionState.trialing)
                    _TrialNote(
                      days: subscription.trialDaysLeft(now),
                      canChoosePlan: role.canManageSubscription,
                    ),
                  if (data.isEmpty)
                    const _FirstSteps()
                  else ...[
                    _AttentionCard(items: data.attention),
                    const SizedBox(height: Gap.md),
                    _MetricGrid(
                      figures: [
                        Figure(
                          '${data.newLeads}',
                          'New leads',
                          caption: '${data.followUpsDue} follow-ups due',
                          onTap: () => context.go('/leads'),
                        ),
                        Figure(
                          '${data.activeCustomers}',
                          'Customers',
                          onTap: () => context.go('/customers'),
                        ),
                        Figure(
                          '${data.openProjects}',
                          'Open projects',
                          onTap: () => context.go('/work?view=projects'),
                        ),
                        Figure(
                          '${data.pendingTasks}',
                          'Pending tasks',
                          caption: data.tasksDueToday == 0
                              ? null
                              : '${data.tasksDueToday} due today',
                          onTap: () => context.go('/work'),
                        ),
                        if (data.showMoney)
                          Figure(
                            money(data.receivedThisMonth, currency),
                            'Monthly revenue',
                            caption: 'This month',
                            onTap: () => context.go('/billing?view=invoices'),
                          ),
                        if (data.showMoney)
                          Figure(
                            '${data.quotationsSent}',
                            'Quotations sent',
                            caption: 'Waiting for a reply',
                            onTap: () => context.go('/billing'),
                          ),
                      ],
                    ),
                    if (data.activity.isNotEmpty) ...[
                      const SectionHeader('Recent activity'),
                      for (final a in data.activity)
                        RuledRow(title: a.text, trailingNote: relativeDay(a.at, now)),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _greeting(DateTime now, String name) {
  final part = now.hour < 12 ? 'Good morning' : (now.hour < 17 ? 'Good afternoon' : 'Good evening');
  return '$part, $name 👋';
}

/// The lime band at the top: menu, business, alerts, and the balance card inside it.
class _Header extends StatelessWidget {
  const _Header({
    required this.greeting,
    required this.date,
    required this.business,
    required this.unread,
    required this.hero,
  });
  final String greeting;
  final String date;
  final String business;
  final int unread;
  final Widget hero;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Palette.lime,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      padding: EdgeInsets.fromLTRB(
        Gap.md,
        MediaQuery.paddingOf(context).top + Gap.sm,
        Gap.md,
        Gap.lg,
      ),
      child: Frame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _RoundButton(
                  label: 'Menu',
                  icon: Icons.menu_rounded,
                  onTap: () => Scaffold.of(context).openDrawer(),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: Gap.md),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: Palette.ink.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      business,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.small.copyWith(color: Palette.ink, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: Gap.sm),
                _RoundButton(
                  label: 'Search',
                  icon: Icons.search_rounded,
                  onTap: () => context.push('/search'),
                ),
                const SizedBox(width: Gap.sm),
                _RoundButton(
                  label: unread > 0 ? 'Alerts, $unread new' : 'Alerts',
                  icon: Icons.notifications_none_rounded,
                  badge: unread,
                  onTap: () => context.push('/notifications'),
                ),
              ],
            ),
            const SizedBox(height: Gap.md),
            Text(greeting, style: Type.title),
            const SizedBox(height: Gap.xs),
            Text(date, style: Type.small.copyWith(color: Palette.ink.withValues(alpha: 0.7))),
            const SizedBox(height: Gap.md),
            hero,
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.badge = 0,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: true,
    excludeSemantics: true,
    child: Tooltip(
      message: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Palette.ink.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22, color: Palette.ink),
              ),
              if (badge > 0)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Palette.clay, shape: BoxShape.circle),
                    child: Text(
                      '$badge',
                      style: Type.micro.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The dark card with the two numbers that matter most today.
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.data, required this.currency});
  final DashboardData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final (bigLabel, big, smallLabel, small) = data.showMoney
        ? (
            'Waiting to be paid',
            money(data.outstanding, currency),
            'Received this month',
            money(data.receivedThisMonth, currency),
          )
        : ('Tasks to do', '${data.pendingTasks}', 'Follow-ups due', '${data.followUpsDue}');
    final onDark = Type.small.copyWith(color: Colors.white70);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        color: Palette.ink,
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: CustomPaint(size: const Size(180, 180), painter: _RingsPainter()),
            ),
            Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(bigLabel, style: onDark),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      big,
                      maxLines: 1,
                      style: Type.bigFigure.copyWith(color: Colors.white, fontSize: 32),
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  Text(smallLabel, style: onDark),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      small,
                      maxLines: 1,
                      style: Type.bigFigure.copyWith(color: Palette.lime, fontSize: 22),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Faint rings behind the numbers, a quiet nod to the reference design.
class _RingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white.withValues(alpha: 0.08);
    final c = size.center(Offset.zero);
    for (var r = 30.0; r <= 90; r += 20) {
      canvas.drawCircle(c, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ShortcutButton extends StatelessWidget {
  const _ShortcutButton({required this.shortcut});
  final _Shortcut shortcut;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 76,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push(shortcut.route),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(color: Palette.ink, shape: BoxShape.circle),
            child: Icon(shortcut.icon, color: Colors.white, size: 26),
          ),
          const SizedBox(height: Gap.sm),
          Text(
            shortcut.label,
            textAlign: TextAlign.center,
            style: Type.small.copyWith(color: Palette.ink, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}

class _AttentionCard extends StatefulWidget {
  const _AttentionCard({required this.items});
  final List<AttentionItem> items;

  @override
  State<_AttentionCard> createState() => _AttentionCardState();
}

class _AttentionCardState extends State<_AttentionCard> {
  static const _preview = 3;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final shown = _all ? items : items.take(_preview).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Needs your attention', style: Type.heading),
          const SizedBox(height: Gap.sm),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.sm),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 30),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Text(
                      "You're all caught up. Nothing urgent today.",
                      style: Type.body.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            for (var i = 0; i < shown.length; i++)
              InkWell(
                onTap: () => context.go(shown[i].route),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: i == 0 ? null : const Border(top: BorderSide(color: Palette.line)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              shown[i].title,
                              style: Type.body.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(shown[i].detail, style: Type.small),
                          ],
                        ),
                      ),
                      if (shown[i].tone == Tone.urgent) ...[
                        const SizedBox(width: Gap.sm),
                        const StatusLabel('Overdue', color: Palette.clay),
                      ],
                    ],
                  ),
                ),
              ),
            if (items.length > _preview)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? 'Show fewer' : 'Show ${items.length - _preview} more'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.figures});
  final List<Widget> figures;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < figures.length; i += 2)
        FigurePair(figures[i], i + 1 < figures.length ? figures[i + 1] : const SizedBox.shrink()),
    ],
  );
}

class _TrialNote extends StatelessWidget {
  const _TrialNote({required this.days, required this.canChoosePlan});
  final int days;
  final bool canChoosePlan;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: Gap.lg),
    padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
    decoration: BoxDecoration(
      color: Palette.lime.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(16),
    ),
    // A wrap, so large text puts the button under the sentence instead of overflowing.
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: Gap.sm),
          child: Text(
            days == 0
                ? 'Your free trial ends today.'
                : '${plural(days, 'day')} left in your free trial.',
            style: Type.small.copyWith(color: Palette.ink, fontWeight: FontWeight.w600),
          ),
        ),
        if (canChoosePlan)
          TextButton(
            onPressed: () => context.push('/subscription'),
            child: const Text('Choose a plan'),
          ),
      ],
    ),
  );
}

class _FirstSteps extends StatelessWidget {
  const _FirstSteps();

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Your workspace is ready', style: Type.heading),
        const SizedBox(height: Gap.xs),
        const Text(
          'Start with the first person who has asked about your work. Everything else builds from there.',
          style: Type.small,
        ),
        const SizedBox(height: Gap.lg),
        FilledButton(
          onPressed: () => context.push('/leads/new'),
          child: const Text('Add your first lead'),
        ),
        const SizedBox(height: Gap.sm),
        OutlinedButton(
          onPressed: () => context.push('/customers/new'),
          child: const Text('Add a customer'),
        ),
      ],
    ),
  );
}
