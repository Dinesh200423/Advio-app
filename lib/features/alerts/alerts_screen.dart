import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/alerts.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});
  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(alertsProvider).syncDueAlerts());
  }

  @override
  Widget build(BuildContext context) {
    final alerts = ref.watch(myAlertsProvider);
    final unread = ref.watch(unreadAlertsProvider);
    final now = ref.watch(nowProvider);
    final me = ref.watch(currentMemberProvider);
    final notifier = ref.read(notificationsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Alerts')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
          child: Frame(
            child: alerts.isEmpty
                ? const EmptyNote(
                    title: 'No alerts yet',
                    body: 'You will see new leads and tasks assigned to you, follow-ups, payments and anything overdue here.',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (unread > 0)
                        TextButton(
                          onPressed: () => notifier.markAllRead(me.id),
                          child: const Text('Mark all as read'),
                        ),
                      for (var i = 0; i < alerts.length; i++)
                        _AlertRow(
                          title: alerts[i].title,
                          body: alerts[i].body,
                          when: relativeDay(alerts[i].at, now),
                          unread: !alerts[i].read,
                          last: i == alerts.length - 1,
                          onTap: () {
                            notifier.markRead(alerts[i].id);
                            final route = alerts[i].route;
                            if (route != null) context.push(route);
                          },
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({
    required this.title,
    required this.body,
    required this.when,
    required this.unread,
    required this.last,
    required this.onTap,
  });
  final String title;
  final String body;
  final String when;
  final bool unread;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: Palette.line)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Type.body.copyWith(
                      fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(body, style: Type.small),
                ],
              ),
            ),
            const SizedBox(width: Gap.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (unread) const StatusLabel('New', color: Palette.moss),
                if (unread) const SizedBox(height: 2),
                Text(when, style: Type.micro),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
