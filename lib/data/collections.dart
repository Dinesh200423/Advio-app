import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities.dart';
import '../domain/enums.dart';
import '../domain/permissions.dart';
import 'backend/backend.dart';
import 'backend/codecs.dart';
import 'ids.dart';
import 'seed.dart';
import 'session.dart';
import 'sync_errors.dart';

/// A list of records with the few operations every module needs.
///
/// In the sample workspace the list lives in memory. For a real account it is loaded from the
/// server, kept current with live updates, and every change is shown at once and then saved;
/// if the server refuses it, the change is rolled back and the reason is shown.
/// Screens read the same providers either way.
abstract class Collection<T> extends Notifier<List<T>> {
  String idOf(T item);

  /// How records map to the server. Null keeps the collection local.
  Codec<T>? get codec;

  /// The sample records (or an empty list) when there is no server.
  List<T> initial();

  Timer? _debounce;
  StreamSubscription<void>? _changes;

  /// Finishes when the first load from the server does. False if it could not be loaded.
  Future<bool> firstLoad = Future.value(true);

  Backend? get _remote => ref.read(remoteProvider);
  String? get _businessId => ref.read(sessionProvider).businessId;

  @override
  List<T> build() {
    final remote = ref.watch(remoteProvider);
    if (remote == null || codec == null) return initial();
    _changes = remote.changes(codec!.table).listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), reload);
    });
    ref.onDispose(() {
      _changes?.cancel();
      _debounce?.cancel();
    });
    firstLoad = Future.microtask(reload);
    return const [];
  }

  /// Fetches the latest from the server. Does nothing in the sample workspace.
  Future<bool> reload() async {
    final remote = _remote;
    final c = codec;
    if (remote == null || c == null) return true;
    try {
      final rows = await remote.select(
        c.table,
        columns: c.columns,
        orderBy: c.orderBy,
        ascending: c.ascending,
      );
      if (ref.mounted) state = [for (final r in rows) c.fromRow(r)];
      return true;
    } on BackendFailure catch (e) {
      ref.read(syncErrorsProvider.notifier).report(e);
      return false;
    }
  }

  /// Runs a server write; on failure undoes the on-screen change and reports why.
  void _send(Future<void> Function(Backend remote, Codec<T> codec) write, void Function() undo) {
    final remote = _remote;
    final c = codec;
    if (remote == null || c == null) return;
    write(remote, c).catchError((Object e) {
      if (!ref.mounted) return;
      undo();
      ref.read(syncErrorsProvider.notifier).report(e);
    });
  }

  /// Swaps in the server's copy (numbers, totals and timestamps it worked out).
  void _replace(T item) {
    if (ref.mounted) state = [for (final e in state) idOf(e) == idOf(item) ? item : e];
  }

  void _setLocal(T item) => state = [for (final e in state) idOf(e) == idOf(item) ? item : e];

  void add(T item) {
    state = [item, ...state];
    _send(
      (r, c) async => _replace(
        c.fromRow(await r.insert(c.table, c.insert(item, _businessId!), columns: c.columns)),
      ),
      () => state = [
        for (final e in state)
          if (idOf(e) != idOf(item)) e,
      ],
    );
  }

  void update(T item) {
    final before = find(idOf(item));
    _setLocal(item);
    _send(
      (r, c) async => _replace(
        c.fromRow(await r.update(c.table, idOf(item), c.patch(item), columns: c.columns)),
      ),
      () {
        if (before != null) _setLocal(before);
      },
    );
  }

  void remove(String id) {
    final before = state;
    state = [
      for (final e in state)
        if (idOf(e) != id) e,
    ];
    _send((r, c) => r.delete(c.table, id), () => state = before);
  }

  T? find(String id) {
    for (final e in state) {
      if (idOf(e) == id) return e;
    }
    return null;
  }

  /// Adds an entry to a lead's, customer's or task's timeline on the server.
  void _addActivity(String column, String id, Interaction entry, void Function() undo) => _send(
    (r, _) => r.insert('activities', {
      'business_id': _businessId,
      column: id,
      'body': entry.text,
      'by_id': entry.byId,
    }, columns: 'id'),
    undo,
  );

  /// The sample records for the demo workspace, nothing for a new account.
  List<T> seeded(List<T> Function(Seed seed) pick) {
    if (!ref.watch(sessionProvider.select((s) => s.demo))) return [];
    return pick(Seed(ref.read(nowProvider)));
  }
}

class Members extends Collection<Member> {
  @override
  String idOf(Member item) => item.id;
  @override
  Codec<Member> get codec => memberCodec;
  @override
  List<Member> initial() {
    final demo = ref.watch(sessionProvider.select((s) => s.demo));
    if (demo) return Seed(ref.read(nowProvider)).members;
    final session = ref.read(sessionProvider);
    return [Member(id: 'owner', name: session.name, email: session.email, role: Role.owner)];
  }

  /// Adds someone to the team. For a real account the server checks the role rules and emails
  /// them an invitation; they join when they confirm it.
  Future<void> invite({
    required String name,
    required String email,
    required String phone,
    required Role role,
  }) async {
    final remote = _remote;
    if (remote == null) {
      add(Member(id: newId(), name: name, email: email, phone: phone, role: role));
      return;
    }
    await remote.invoke('invite-member', {
      'name': name,
      'email': email,
      'phone': phone,
      'role': role.name,
    });
    await reload();
  }
}

class Expenses extends Collection<Expense> {
  @override
  String idOf(Expense item) => item.id;
  @override
  Codec<Expense> get codec => expenseCodec;
  @override
  List<Expense> initial() => seeded((s) => s.expenses);
}

class Catalog extends Collection<CatalogItem> {
  @override
  String idOf(CatalogItem item) => item.id;
  @override
  Codec<CatalogItem> get codec => catalogCodec;
  @override
  List<CatalogItem> initial() => seeded((s) => s.catalog);
}

class Leads extends Collection<Lead> {
  @override
  String idOf(Lead item) => item.id;
  @override
  Codec<Lead> get codec => leadCodec;
  @override
  List<Lead> initial() => seeded((s) => s.leads);

  /// Adds a line to the lead's history, newest first.
  void logNote(String id, String text, String byId) {
    final lead = find(id);
    if (lead == null) return;
    final entry = Interaction(at: ref.read(nowProvider), text: text, byId: byId);
    _setLocal(lead.copyWith(history: [entry, ...lead.history]));
    _addActivity('lead_id', id, entry, () => _setLocal(lead));
  }

  void moveTo(String id, LeadStage stage, String byId) {
    final lead = find(id);
    if (lead == null || lead.stage == stage) return;
    update(lead.copyWith(stage: stage));
    logNote(id, 'Moved to ${stage.label}', byId);
  }

  /// Turns a lead into a customer: copies the contact details, marks the lead won and notes it.
  /// Returns the new customer's id.
  Future<String> convert(Lead lead, String byId) async {
    final remote = _remote;
    if (remote != null) {
      final customerId = await remote.rpc('convert_lead', {'lead': lead.id}) as String;
      await Future.wait([reload(), ref.read(customersProvider.notifier).reload()]);
      return customerId;
    }
    final now = ref.read(nowProvider);
    final customer = Customer(
      id: newId(),
      name: lead.name,
      company: lead.company,
      phone: lead.phone,
      email: lead.email,
      notes: lead.notes,
      createdAt: now,
      leadId: lead.id,
    );
    ref.read(customersProvider.notifier).add(customer);
    update(
      lead.copyWith(
        stage: LeadStage.won,
        customerId: customer.id,
        clearFollowUp: true,
        history: [
          Interaction(at: now, text: 'Converted to customer', byId: byId),
          ...lead.history,
        ],
      ),
    );
    return customer.id;
  }
}

class Customers extends Collection<Customer> {
  @override
  String idOf(Customer item) => item.id;
  @override
  Codec<Customer> get codec => customerCodec;
  @override
  List<Customer> initial() => seeded((s) => s.customers);

  void logNote(String id, String text, String byId) {
    final customer = find(id);
    if (customer == null) return;
    final entry = Interaction(at: ref.read(nowProvider), text: text, byId: byId);
    _setLocal(customer.copyWith(history: [entry, ...customer.history]));
    _addActivity('customer_id', id, entry, () => _setLocal(customer));
  }
}

class Projects extends Collection<Project> {
  @override
  String idOf(Project item) => item.id;
  @override
  Codec<Project> get codec => projectCodec;
  @override
  List<Project> initial() => seeded((s) => s.projects);

  void toggleMilestone(String id, int index) {
    final project = find(id);
    if (project == null || index >= project.milestones.length) return;
    final list = [...project.milestones];
    list[index] = Milestone(title: list[index].title, done: !list[index].done);
    update(project.copyWith(milestones: list));
  }

  void addMilestone(String id, String title) {
    final project = find(id);
    if (project == null) return;
    update(
      project.copyWith(
        milestones: [
          ...project.milestones,
          Milestone(title: title),
        ],
      ),
    );
  }

  void removeMilestone(String id, int index) {
    final project = find(id);
    if (project == null) return;
    final list = [...project.milestones]..removeAt(index);
    update(project.copyWith(milestones: list));
  }
}

class Tasks extends Collection<Task> {
  @override
  String idOf(Task item) => item.id;
  @override
  Codec<Task> get codec => taskCodec;
  @override
  List<Task> initial() => seeded((s) => s.tasks);

  void setStatus(String id, TaskStatus status) {
    final task = find(id);
    if (task != null && task.status != status) update(task.copyWith(status: status));
  }

  void comment(String id, String text, String byId) {
    final task = find(id);
    if (task == null) return;
    final entry = Interaction(at: ref.read(nowProvider), text: text, byId: byId);
    _setLocal(task.copyWith(comments: [entry, ...task.comments]));
    _addActivity('task_id', id, entry, () => _setLocal(task));
  }
}

class Quotations extends Collection<Quotation> {
  @override
  String idOf(Quotation item) => item.id;
  @override
  Codec<Quotation> get codec => quotationCodec;
  @override
  List<Quotation> initial() => seeded((s) => s.quotations);

  void setStatus(String id, QuotationStatus status) {
    final q = find(id);
    if (q != null && q.status != status) update(q.copyWith(status: status));
  }
}

class Invoices extends Collection<Invoice> {
  @override
  String idOf(Invoice item) => item.id;
  @override
  Codec<Invoice> get codec => invoiceCodec;
  @override
  List<Invoice> initial() => seeded((s) => s.invoices);

  void setStatus(String id, InvoiceStatus status) {
    final i = find(id);
    if (i != null && i.status != status) update(i.copyWith(status: status));
  }
}

class Payments extends Collection<Payment> {
  @override
  String idOf(Payment item) => item.id;
  @override
  Codec<Payment> get codec => paymentCodec;
  @override
  List<Payment> initial() => seeded((s) => s.payments);
}

class Notifications extends Collection<AppNotification> {
  @override
  String idOf(AppNotification item) => item.id;
  @override
  Codec<AppNotification> get codec => notificationCodec;
  @override
  List<AppNotification> initial() => seeded((s) => s.notifications);

  /// Alerts a person, unless they have already had an alert with the same key.
  /// For a real account the server creates alerts, so this only runs in the sample workspace.
  void send({
    required Iterable<String> userIds,
    required String title,
    required String body,
    String? route,
    String? key,
  }) {
    if (_remote != null) return;
    final now = ref.read(nowProvider);
    final fresh = <AppNotification>[];
    for (final userId in userIds.toSet()) {
      final seen = key != null && state.any((n) => n.userId == userId && n.key == key);
      if (seen) continue;
      fresh.add(
        AppNotification(
          id: newId(),
          userId: userId,
          title: title,
          body: body,
          at: now,
          route: route,
          key: key,
        ),
      );
    }
    if (fresh.isNotEmpty) state = [...fresh, ...state];
  }

  void markRead(String id) {
    final n = find(id);
    if (n != null && !n.read) update(n.copyWith(read: true));
  }

  void markAllRead(String userId) {
    final before = state;
    state = [for (final n in state) n.userId == userId && !n.read ? n.copyWith(read: true) : n];
    _send(
      (r, c) => r.updateWhere(c.table, {'member_id': userId, 'read': false}, {'read': true}),
      () => state = before,
    );
  }
}

final membersProvider = NotifierProvider<Members, List<Member>>(Members.new);
final leadsProvider = NotifierProvider<Leads, List<Lead>>(Leads.new);
final customersProvider = NotifierProvider<Customers, List<Customer>>(Customers.new);
final projectsProvider = NotifierProvider<Projects, List<Project>>(Projects.new);
final tasksProvider = NotifierProvider<Tasks, List<Task>>(Tasks.new);
final quotationsProvider = NotifierProvider<Quotations, List<Quotation>>(Quotations.new);
final invoicesProvider = NotifierProvider<Invoices, List<Invoice>>(Invoices.new);
final catalogProvider = NotifierProvider<Catalog, List<CatalogItem>>(Catalog.new);
final expensesProvider = NotifierProvider<Expenses, List<Expense>>(Expenses.new);
final paymentsProvider = NotifierProvider<Payments, List<Payment>>(Payments.new);
final notificationsProvider = NotifierProvider<Notifications, List<AppNotification>>(
  Notifications.new,
);

/// Fetches everything again, e.g. when the app comes back to the front after a while.
Future<void> refreshAll(Ref ref) async {
  await Future.wait([
    ref.read(businessProvider.notifier).reload(),
    ref.read(subscriptionProvider.notifier).reload(),
    ref.read(membersProvider.notifier).reload(),
    ref.read(leadsProvider.notifier).reload(),
    ref.read(customersProvider.notifier).reload(),
    ref.read(projectsProvider.notifier).reload(),
    ref.read(tasksProvider.notifier).reload(),
    ref.read(quotationsProvider.notifier).reload(),
    ref.read(invoicesProvider.notifier).reload(),
    ref.read(expensesProvider.notifier).reload(),
    ref.read(catalogProvider.notifier).reload(),
    ref.read(paymentsProvider.notifier).reload(),
    ref.read(notificationsProvider.notifier).reload(),
  ]);
}

final refreshAllProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => refreshAll(ref),
);

/// Waits until everything has been fetched once. False if something could not be fetched in time.
/// A page opened straight from its address needs this: a form opened before its record arrives
/// would be blank, and saving it would overwrite the real details.
Future<bool> workspaceLoaded(Ref ref) async {
  final loads = await Future.wait([
    ref.read(businessProvider.notifier).firstLoad,
    ref.read(subscriptionProvider.notifier).firstLoad,
    ref.read(membersProvider.notifier).firstLoad,
    ref.read(leadsProvider.notifier).firstLoad,
    ref.read(customersProvider.notifier).firstLoad,
    ref.read(projectsProvider.notifier).firstLoad,
    ref.read(tasksProvider.notifier).firstLoad,
    ref.read(quotationsProvider.notifier).firstLoad,
    ref.read(invoicesProvider.notifier).firstLoad,
    ref.read(expensesProvider.notifier).firstLoad,
    ref.read(catalogProvider.notifier).firstLoad,
    ref.read(paymentsProvider.notifier).firstLoad,
    ref.read(notificationsProvider.notifier).firstLoad,
  ]).timeout(const Duration(seconds: 15), onTimeout: () => const [false]);
  return !loads.contains(false);
}

/// Demo only: lets the owner preview the app as another team member to see what each role can do.
class PreviewAs extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;
}

final previewAsProvider = NotifierProvider<PreviewAs, String?>(PreviewAs.new);

/// The signed-in person. For a real account it is their own member record; in the sample
/// workspace it is the owner, or whoever is being previewed.
final currentMemberProvider = Provider<Member>((ref) {
  final members = ref.watch(membersProvider);
  final session = ref.watch(sessionProvider);
  if (session.memberId != null) {
    return members.where((m) => m.id == session.memberId).firstOrNull ??
        Member(id: session.memberId!, name: session.name, email: session.email, role: session.role);
  }
  final preview = ref.watch(previewAsProvider);
  return members.where((m) => m.id == preview && m.active).firstOrNull ?? members.first;
});

/// Leads this person may see: everything, or for staff only what is assigned to them.
/// The server applies the same rule, so this only matters in the sample workspace.
final visibleLeadsProvider = Provider<List<Lead>>((ref) {
  final me = ref.watch(currentMemberProvider);
  final all = ref.watch(leadsProvider);
  return me.role.seesEverything ? all : all.where((l) => l.ownerId == me.id).toList();
});

final visibleTasksProvider = Provider<List<Task>>((ref) {
  final me = ref.watch(currentMemberProvider);
  final all = ref.watch(tasksProvider);
  return me.role.seesEverything ? all : all.where((t) => t.assigneeId == me.id).toList();
});

/// Alerts for the signed-in person, newest first.
final myAlertsProvider = Provider<List<AppNotification>>((ref) {
  final me = ref.watch(currentMemberProvider).id;
  return ref.watch(notificationsProvider).where((n) => n.userId == me).toList()
    ..sort((a, b) => b.at.compareTo(a.at));
});

final unreadAlertsProvider = Provider<int>(
  (ref) => ref.watch(myAlertsProvider).where((n) => !n.read).length,
);
