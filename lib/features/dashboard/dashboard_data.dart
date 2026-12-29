import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/billing.dart';
import '../../data/collections.dart';
import '../../data/session.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../ui/format.dart';

enum Tone { normal, urgent }

class AttentionItem {
  const AttentionItem({
    required this.title,
    required this.detail,
    required this.route,
    this.tone = Tone.normal,
  });
  final String title;
  final String detail;
  final String route;
  final Tone tone;
}

class ActivityItem {
  const ActivityItem(this.text, this.at);
  final String text;
  final DateTime at;
}

class DashboardData {
  const DashboardData({
    required this.newLeads,
    required this.followUpsDue,
    required this.activeCustomers,
    required this.openProjects,
    required this.pendingTasks,
    required this.quotationsSent,
    required this.outstanding,
    required this.receivedByMonth,
    required this.tasksDueToday,
    required this.attention,
    required this.activity,
    required this.isEmpty,
    this.showMoney = true,
  });

  final int newLeads;
  final int followUpsDue;
  final int activeCustomers;
  final int openProjects;
  final int pendingTasks;
  final int quotationsSent;
  final double outstanding;

  /// What customers paid in each of the last six months, this month last.
  final List<double> receivedByMonth;
  double get receivedThisMonth => receivedByMonth.last;
  final int tasksDueToday;
  final List<AttentionItem> attention;
  final List<ActivityItem> activity;
  final bool isEmpty;

  /// Staff do not see invoices, payments or quotations, so the money figures are left out for them.
  final bool showMoney;
}

final dashboardProvider = Provider<DashboardData>((ref) {
  final now = ref.watch(nowProvider);
  final today = DateTime(now.year, now.month, now.day);
  final leads = ref.watch(visibleLeadsProvider).where((l) => !l.archived).toList();
  final currency = ref.watch(businessProvider.select((b) => b.currency));
  final showMoney = ref.watch(currentMemberProvider).role.canSeeMoney;
  final customers = ref.watch(customersProvider).where((c) => !c.archived).toList();
  final projects = ref.watch(projectsProvider);
  final tasks = ref.watch(visibleTasksProvider);
  final quotations = showMoney ? ref.watch(quotationsProvider) : <Quotation>[];
  final payments = showMoney ? ref.watch(paymentsProvider) : <Payment>[];

  bool dueOnOrBefore(DateTime? d) => d != null && !d.isAfter(today);
  final followUps = leads.where((l) => l.stage.isOpen && dueOnOrBefore(l.followUp)).toList();
  final openTasks = tasks.where((t) => t.status != TaskStatus.completed).toList();
  final overdueTasks = openTasks.where((t) => t.isOverdue(now)).toList();
  final dueToday = openTasks
      .where((t) => t.due != null && DateTime(t.due!.year, t.due!.month, t.due!.day) == today)
      .toList();

  final views = showMoney ? ref.watch(invoiceViewsProvider) : <InvoiceView>[];
  final overdueInvoices = [
    for (final v in views)
      if (v.status == InvoiceStatus.overdue) v,
  ];
  final outstanding = views.where((v) => v.isOwed).fold(0.0, (sum, v) => sum + v.balance);

  String customerName(String id) =>
      customers.where((c) => c.id == id).map((c) => c.displayName).firstOrNull ?? 'a customer';

  final attention = <AttentionItem>[
    for (final InvoiceView(invoice: i, :balance) in overdueInvoices)
      AttentionItem(
        title: '${i.number} is overdue',
        detail:
            '${customerName(i.customerId)} owes ${money(balance, currency)}, due ${_ago(i.dueDate, today)}',
        route: '/billing/invoices/${i.id}',
        tone: Tone.urgent,
      ),
    for (final t in overdueTasks)
      AttentionItem(
        title: t.title,
        detail: 'Task overdue since ${_ago(t.due!, today)}',
        route: '/work/tasks/${t.id}',
        tone: Tone.urgent,
      ),
    for (final l in followUps)
      AttentionItem(
        title: 'Follow up with ${l.displayName}',
        detail: l.followUp == today ? 'Due today' : 'Missed ${_ago(l.followUp!, today)}',
        route: '/leads/${l.id}',
      ),
    for (final t in dueToday)
      AttentionItem(title: t.title, detail: 'Task due today', route: '/work/tasks/${t.id}'),
  ];

  final activity = <ActivityItem>[
    for (final l in leads) ActivityItem('New lead: ${l.displayName}', l.createdAt),
    for (final p in payments)
      ActivityItem('Payment of ${money(p.amount, currency)} recorded', p.date),
    for (final q in quotations) ActivityItem('${q.number} ${q.status.label.toLowerCase()}', q.date),
  ]..sort((a, b) => b.at.compareTo(a.at));

  return DashboardData(
    newLeads: leads.where((l) => l.stage == LeadStage.newLead).length,
    followUpsDue: followUps.length,
    activeCustomers: customers.length,
    openProjects: projects
        .where((p) => p.status == ProjectStatus.active || p.status == ProjectStatus.planned)
        .length,
    pendingTasks: openTasks.length,
    quotationsSent: quotations.where((q) => q.effectiveStatus(now) == QuotationStatus.sent).length,
    outstanding: outstanding,
    receivedByMonth: [
      for (var back = 5; back >= 0; back--)
        payments
            .where((p) => (now.year - p.date.year) * 12 + now.month - p.date.month == back)
            .fold(0.0, (s, p) => s + p.amount),
    ],
    tasksDueToday: dueToday.length,
    attention: attention,
    activity: activity.take(5).toList(),
    isEmpty: leads.isEmpty && customers.isEmpty && tasks.isEmpty && views.isEmpty,
    showMoney: showMoney,
  );
});

String _ago(DateTime d, DateTime today) {
  final days = today.difference(DateTime(d.year, d.month, d.day)).inDays;
  return days <= 0 ? 'today' : (days == 1 ? 'yesterday' : '$days days ago');
}
