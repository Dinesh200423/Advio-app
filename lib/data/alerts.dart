import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities.dart';
import '../domain/enums.dart';
import '../ui/format.dart';
import 'billing.dart';
import 'collections.dart';
import 'lookup.dart';
import 'session.dart';

/// Creates the alerts people see. Event alerts fire when something happens; time-based ones
/// (due today, overdue, trial ending) are worked out by [syncDueAlerts]. The backend will
/// run the same rules on a schedule.
class Alerts {
  Alerts(this._ref);
  final Ref _ref;

  Notifications get _out => _ref.read(notificationsProvider.notifier);
  String get _me => _ref.read(currentMemberProvider).id;

  /// Owners and admins other than the person who just did the thing.
  Iterable<String> _managersExceptMe() => _ref
      .read(membersProvider)
      .where((m) => m.active && (m.role == Role.owner || m.role == Role.admin) && m.id != _me)
      .map((m) => m.id);

  void leadAssigned(Lead lead) {
    final owner = lead.ownerId;
    if (owner == null || owner == _me) return;
    _out.send(
      userIds: [owner],
      title: 'A lead was assigned to you',
      body: lead.displayName,
      route: '/leads/${lead.id}',
      key: 'lead-assigned:${lead.id}:$owner',
    );
  }

  void taskAssigned(Task task) {
    final who = task.assigneeId;
    if (who == null || who == _me) return;
    _out.send(
      userIds: [who],
      title: 'A task was assigned to you',
      body: task.title,
      route: '/work/tasks/${task.id}',
      key: 'task-assigned:${task.id}:$who',
    );
  }

  void quotationDecided(Quotation q, String customerName) {
    if (q.status != QuotationStatus.accepted && q.status != QuotationStatus.rejected) return;
    _out.send(
      userIds: _managersExceptMe(),
      title: 'Quotation ${q.number} was ${q.status.label.toLowerCase()}',
      body: customerName,
      route: '/billing/quotations/${q.id}',
      key: 'quotation-${q.status.name}:${q.id}',
    );
  }

  void invoiceIssued(Invoice i, String customerName) {
    _out.send(
      userIds: _managersExceptMe(),
      title: 'Invoice ${i.number} was issued',
      body: customerName,
      route: '/billing/invoices/${i.id}',
      key: 'invoice-issued:${i.id}',
    );
  }

  void paymentRecorded(Payment p, Invoice i, String customerName, String currency) {
    _out.send(
      userIds: _managersExceptMe(),
      title: 'Payment of ${money(p.amount, currency)} recorded',
      body: '$customerName, ${i.number}',
      route: '/billing/invoices/${i.id}',
      key: 'payment:${p.id}',
    );
  }

  /// Adds the alerts for things that are due or late right now, for the signed-in person.
  /// Safe to call as often as you like: each one is only ever created once.
  void syncDueAlerts() {
    final now = _ref.read(nowProvider);
    final today = DateTime(now.year, now.month, now.day);
    final me = _ref.read(currentMemberProvider);
    DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

    for (final t in _ref.read(tasksProvider)) {
      if (t.assigneeId != me.id || t.status == TaskStatus.completed || t.due == null) continue;
      if (day(t.due!) == today) {
        _out.send(
          userIds: [me.id],
          title: 'Task due today',
          body: t.title,
          route: '/work/tasks/${t.id}',
          key: 'task-due:${t.id}:${today.toIso8601String()}',
        );
      } else if (t.isOverdue(now)) {
        _out.send(
          userIds: [me.id],
          title: 'Task overdue',
          body: t.title,
          route: '/work/tasks/${t.id}',
          key: 'task-overdue:${t.id}',
        );
      }
    }

    for (final l in _ref.read(leadsProvider)) {
      final due = l.followUp;
      if (l.archived || !l.stage.isOpen || l.ownerId != me.id || due == null) continue;
      if (!day(due).isAfter(today)) {
        _out.send(
          userIds: [me.id],
          title: 'Follow-up due',
          body: l.displayName,
          route: '/leads/${l.id}',
          key: 'followup:${l.id}:${day(due).toIso8601String()}',
        );
      }
    }

    if (me.role == Role.owner || me.role == Role.admin) {
      final customers = _ref.read(customersProvider);
      for (final v in _ref.read(invoiceViewsProvider)) {
        if (v.status != InvoiceStatus.overdue) continue;
        _out.send(
          userIds: [me.id],
          title: 'Invoice ${v.invoice.number} is overdue',
          body: '${customers.nameOf(v.invoice.customerId) ?? 'A customer'} has an unpaid balance',
          route: '/billing/invoices/${v.invoice.id}',
          key: 'invoice-overdue:${v.invoice.id}',
        );
      }
    }

    if (me.role == Role.owner) {
      final sub = _ref.read(subscriptionProvider);
      final left = sub.trialDaysLeft(now);
      if (sub.state == SubscriptionState.trialing && left <= 3) {
        _out.send(
          userIds: [me.id],
          title: left == 0
              ? 'Your free trial ends today'
              : 'Your free trial ends in ${plural(left, 'day')}',
          body: 'Choose a plan to keep using ADVIO.',
          route: '/subscription',
          key: 'trial-ending:$left',
        );
      }
    }
  }
}

final alertsProvider = Provider<Alerts>(Alerts.new);
