import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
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
import '../shell/app_menu.dart';
import 'dashboard_data.dart';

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

    return PageScroll(
      top: Gap.sm,
      onRefresh: ref.read(refreshAllProvider),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              RoundButton(
                label: 'Menu',
                icon: Icons.menu_rounded,
                onTap: () => openAppMenu(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  business.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              RoundButton(
                label: 'Search',
                icon: Icons.search_rounded,
                onTap: () => context.push('/search'),
              ),
              const SizedBox(width: Gap.sm),
              RoundButton(
                label: unread > 0 ? 'Alerts, $unread new' : 'Alerts',
                icon: Icons.notifications_none_rounded,
                badge: unread,
                onTap: () => context.push('/notifications'),
              ),
            ],
          ),
          const SizedBox(height: Gap.lg),
          Text('${_greeting(now)},\n${member.firstName}', style: Type.display),
          const SizedBox(height: Gap.sm),
          Text(DateFormat('EEEE, d MMMM').format(now), style: Type.small.copyWith(fontSize: 14)),
          const SizedBox(height: Gap.lg),
          if (data.isEmpty)
            const _FirstSteps()
          else ...[
            _TodayCard(data: data, currency: currency),
            const SizedBox(height: 12),
            _CreateBar(role: role),
            const SizedBox(height: 12),
            FigurePair(
              _Stat(
                '${data.pendingTasks}',
                'Tasks to do',
                note: data.tasksDueToday == 0 ? null : '${data.tasksDueToday} due today',
                onTap: () => context.go('/work'),
              ),
              data.showMoney
                  ? _Stat(
                      money(data.receivedThisMonth, currency),
                      'Received this month',
                      dark: true,
                      onTap: () => context.go('/billing?view=invoices'),
                    )
                  : _Stat(
                      '${data.followUpsDue}',
                      'Follow-ups due',
                      dark: true,
                      onTap: () => context.go('/leads'),
                    ),
            ),
            FigurePair(
              _Stat('${data.newLeads}', 'New leads', onTap: () => context.go('/leads')),
              data.showMoney
                  ? _Stat(
                      '${data.quotationsSent}',
                      data.quotationsSent == 1 ? 'Quote awaiting reply' : 'Quotes awaiting reply',
                      onTap: () => context.go('/billing'),
                    )
                  : _Stat(
                      '${data.openProjects}',
                      'Open projects',
                      onTap: () => context.go('/work?view=projects'),
                    ),
            ),
            if (data.attention.length > 1) _AttentionList(items: data.attention.sublist(1)),
          ],
          if (subscription.state == SubscriptionState.trialing) ...[
            const SizedBox(height: Gap.md),
            _TrialNote(
              days: subscription.trialDaysLeft(now),
              canChoosePlan: role.canManageSubscription,
            ),
          ],
          if (data.activity.isNotEmpty) ...[
            const SectionHeader('Recent activity'),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
              child: Column(
                children: [
                  for (final a in data.activity)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Expanded(child: Text(a.text, style: Type.body)),
                          const SizedBox(width: Gap.sm),
                          Text(relativeDay(a.at, now), style: Type.micro),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _greeting(DateTime now) =>
    now.hour < 12 ? 'Good morning' : (now.hour < 17 ? 'Good afternoon' : 'Good evening');

/// The dark card: what you are owed, how money has come in, and the one thing to do first.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.data, required this.currency});
  final DashboardData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final first = data.attention.firstOrNull;
    final (label, figure) = data.showMoney
        ? ('Waiting to be paid', money(data.outstanding, currency))
        : ('Tasks to do', '${data.pendingTasks}');
    final onDark = Type.small.copyWith(color: Colors.white70);
    final charted = data.receivedByMonth.any((v) => v > 0);

    return Container(
      decoration: BoxDecoration(color: Palette.ink, borderRadius: BorderRadius.circular(34)),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: onDark),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    figure,
                    maxLines: 1,
                    style: Type.bigFigure.copyWith(
                      color: Colors.white,
                      fontSize: 40,
                      letterSpacing: -1.6,
                    ),
                  ),
                ),
                if (charted) ...[
                  const SizedBox(height: Gap.sm),
                  SizedBox(
                    height: 72,
                    width: double.infinity,
                    child: CustomPaint(painter: _ReceivedLine(data.receivedByMonth)),
                  ),
                  const SizedBox(height: Gap.sm),
                  Text('Money received, last six months', style: onDark.copyWith(fontSize: 12)),
                ],
              ],
            ),
          ),
          Material(
            color: const Color(0xFF26282B),
            borderRadius: BorderRadius.circular(26),
            child: InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap: first == null ? null : () => context.go(first.route),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                child: first == null
                    ? Text(
                        "You're all caught up. Nothing urgent today.",
                        style: Type.body.copyWith(color: Colors.white),
                      )
                    : _Suggestion(item: first),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.item});
  final AttentionItem item;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Do this first', style: Type.micro.copyWith(color: Palette.lime)),
        const SizedBox(height: 2),
        Text(
          item.title,
          style: Type.body.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(item.detail, style: Type.small.copyWith(color: Colors.white70)),
      ],
    );
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
      child: Text('Open', style: Type.body.copyWith(height: 1.2, fontWeight: FontWeight.w600)),
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [words, const SizedBox(height: 12), pill],
      );
    }
    return Row(
      children: [
        Expanded(child: words),
        const SizedBox(width: 12),
        pill,
      ],
    );
  }
}

/// Six months of money received as one lime line, ending in a dot at this month.
class _ReceivedLine extends CustomPainter {
  const _ReceivedLine(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 6.0;
    final peak = values.reduce(math.max);
    final step = (size.width - inset * 2) / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          inset + i * step,
          size.height - inset - values[i] / peak * (size.height - 2 * inset),
        ),
    ];
    final faint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (final p in points) {
      canvas.drawLine(Offset(p.dx, 0), Offset(p.dx, size.height), faint);
    }
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i], mid = (a.dx + b.dx) / 2;
      // Level at every month, so the curve never dips below a value that was really there.
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = Palette.lime,
    );
    canvas.drawCircle(points.last, 6, Paint()..color = Palette.lime);
    canvas.drawCircle(points.last, 2.5, Paint()..color = Palette.ink);
  }

  @override
  bool shouldRepaint(_ReceivedLine old) => !listEquals(old.values, values);
}

/// The one lime action on Home. It opens a short list of what can be added.
class _CreateBar extends StatelessWidget {
  const _CreateBar({required this.role});
  final Role role;

  Future<void> _choose(BuildContext context) async {
    final choices = [
      if (role.canSeeMoney) ...[
        ('Invoice', 'Bill a customer', Icons.receipt_long_outlined, '/billing/invoices/new'),
        ('Quotation', 'Price a job', Icons.request_quote_outlined, '/billing/quotations/new'),
      ],
      ('Lead', 'Someone asked about your work', Icons.person_add_alt_1_outlined, '/leads/new'),
      ('Customer', 'Someone you work for', Icons.groups_outlined, '/customers/new'),
      ('Task', 'Something to get done', Icons.task_alt_outlined, '/work/tasks/new'),
      if (role.canSeeMoney)
        ('Expense', 'Something you paid for', Icons.payments_outlined, '/expenses/new'),
    ];
    final route = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Create new', style: Type.title),
              const SizedBox(height: Gap.md),
              for (final (label, hint, icon, route) in choices)
                RuledRow(
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(color: Palette.ink, shape: BoxShape.circle),
                    child: Icon(icon, size: 21, color: Palette.lime),
                  ),
                  title: label,
                  subtitle: hint,
                  onTap: () => Navigator.pop(sheet, route),
                ),
            ],
          ),
        ),
      ),
    );
    if (route != null && context.mounted) context.push(route);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Tappable(
      radius: 40,
      decoration: BoxDecoration(color: Palette.lime, borderRadius: BorderRadius.circular(40)),
      onTap: () => _choose(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 13, 13, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Create new',
                    style: Type.heading.copyWith(fontSize: 20, letterSpacing: -0.5),
                  ),
                  Text(
                    role.canSeeMoney
                        ? 'Invoice, quotation, lead or task'
                        : 'Lead, customer or task',
                    style: Type.small.copyWith(color: Palette.ink.withValues(alpha: 0.72)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gap.sm),
            Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(color: Palette.ink, shape: BoxShape.circle),
              child: const Icon(Icons.add_rounded, color: Colors.white),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.note, this.dark = false, required this.onTap});
  final String value;
  final String label;
  final String? note;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tappable(
    radius: 34,
    decoration: BoxDecoration(
      color: dark ? Palette.ink : Palette.surface,
      borderRadius: BorderRadius.circular(34),
    ),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: Type.bigFigure.copyWith(color: dark ? Palette.lime : Palette.ink),
            ),
          ),
          Text(label, style: Type.small.copyWith(color: dark ? Colors.white70 : null)),
          if (note != null)
            Text(
              note!,
              style: Type.small.copyWith(color: Palette.link, fontWeight: FontWeight.w600),
            ),
        ],
      ),
    ),
  );
}

/// Everything else that is late or due, after the one on the dark card.
class _AttentionList extends StatefulWidget {
  const _AttentionList({required this.items});
  final List<AttentionItem> items;

  @override
  State<_AttentionList> createState() => _AttentionListState();
}

class _AttentionListState extends State<_AttentionList> {
  static const _preview = 3;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Next up'),
        for (final item in _all ? items : items.take(_preview))
          RuledRow(
            title: item.title,
            subtitle: item.detail,
            trailing: item.tone == Tone.urgent
                ? const StatusLabel('Overdue', color: Palette.clay)
                : const Icon(Icons.chevron_right_rounded, color: Palette.mute),
            onTap: () => context.go(item.route),
          ),
        if (items.length > _preview)
          TextButton(
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Show fewer' : 'Show ${items.length - _preview} more'),
          ),
      ],
    );
  }
}

class _TrialNote extends StatelessWidget {
  const _TrialNote({required this.days, required this.canChoosePlan});
  final int days;
  final bool canChoosePlan;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
    decoration: BoxDecoration(color: Palette.limeSoft, borderRadius: BorderRadius.circular(16)),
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
