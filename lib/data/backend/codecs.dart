import '../../domain/entities.dart';
import '../../domain/enums.dart';

/// Converts between database rows and app records.
///
/// Each record type has `fromRow`, plus `insert` and `patch` maps holding exactly the columns
/// the app may write (see the grants in supabase/migrations). Columns the server owns (totals,
/// numbers, timestamps, who recorded a payment) are read but never sent.
class Codec<T> {
  const Codec({
    required this.table,
    required this.fromRow,
    required this.insert,
    required this.patch,
    this.columns = '*',
    this.orderBy = 'created_at',
    this.ascending = false,
  });

  final String table;
  final String columns;

  /// Newest first by default, like records added in the app.
  final String orderBy;
  final bool ascending;
  final T Function(Map<String, dynamic> row) fromRow;
  final Map<String, dynamic> Function(T item, String businessId) insert;
  final Map<String, dynamic> Function(T item) patch;
}

// Values ---------------------------------------------------------------------------------------

String? _date(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parseDate(Object? v) {
  if (v == null) return null;
  final d = DateTime.parse(v as String);
  // Calendar dates stay calendar dates; moments are shown in local time.
  return v.length == 10 ? DateTime(d.year, d.month, d.day) : d.toLocal();
}

double _num(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
String _str(Object? v) => v as String? ?? '';

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.where((e) => e.name == name).firstOrNull ?? fallback;

List<Interaction> _timeline(Object? rows) {
  if (rows is! List) return const [];
  final list = [
    for (final r in rows.cast<Map<String, dynamic>>())
      Interaction(at: _parseDate(r['at'])!, text: _str(r['body']), byId: _str(r['by_id'])),
  ]..sort((a, b) => b.at.compareTo(a.at));
  return list;
}

List<LineItem> _items(Object? v) => [
  for (final i in (v as List? ?? const []).cast<Map<String, dynamic>>())
    LineItem(
      description: _str(i['description']),
      quantity: _num(i['quantity']),
      rate: _num(i['rate']),
      hsn: _str(i['hsn']),
      taxRate: i['tax_rate'] == null ? null : _num(i['tax_rate']),
    ),
];

List<Map<String, dynamic>> _itemsRow(List<LineItem> items) => [
  for (final i in items)
    {
      'description': i.description,
      'quantity': i.quantity,
      'rate': i.rate,
      'hsn': i.hsn,
      'tax_rate': i.taxRate,
    },
];

/// Paid, partly paid and overdue are worked out from payments, so only these are stored.
String _invoiceStatus(InvoiceStatus s) => switch (s) {
  InvoiceStatus.draft => 'draft',
  InvoiceStatus.cancelled => 'cancelled',
  _ => 'issued',
};

/// Expired is worked out from the validity date.
String _quotationStatus(QuotationStatus s) => s == QuotationStatus.expired ? 'sent' : s.name;

// Records --------------------------------------------------------------------------------------

Business businessFromRow(Map<String, dynamic> r) => Business(
  name: _str(r['name']),
  type: _str(r['type']),
  currency: _str(r['currency']),
  timezone: _str(r['timezone']),
  email: _str(r['email']),
  phone: _str(r['phone']),
  address: _str(r['address']),
  taxLabel: _str(r['tax_label']),
  taxRate: _num(r['tax_rate']),
  quotePrefix: _str(r['quote_prefix']),
  invoicePrefix: _str(r['invoice_prefix']),
  terms: _str(r['terms']),
  taxId: _str(r['tax_id']),
  paymentDetails: _str(r['payment_details']),
  logoPath: r['logo_path'] as String?,
  stateCode: _str(r['state_code']),
);

Map<String, dynamic> businessPatch(Business b) => {
  'name': b.name,
  'type': b.type,
  'currency': b.currency,
  'timezone': b.timezone,
  'email': b.email,
  'phone': b.phone,
  'address': b.address,
  'tax_label': b.taxLabel,
  'tax_rate': b.taxRate,
  'quote_prefix': b.quotePrefix,
  'invoice_prefix': b.invoicePrefix,
  'terms': b.terms,
  'tax_id': b.taxId,
  'payment_details': b.paymentDetails,
  'logo_path': b.logoPath,
  'state_code': b.stateCode,
};

Subscription subscriptionFromRow(Map<String, dynamic> r) => Subscription(
  state: _enum(SubscriptionState.values, r['state'], SubscriptionState.expired),
  trialEndsAt: _parseDate(r['trial_ends_at'])!,
  renewsAt: _parseDate(r['renews_at']),
);

final memberCodec = Codec<Member>(
  table: 'members',
  ascending: true,
  fromRow: (r) => Member(
    id: r['id'] as String,
    name: _str(r['name']),
    email: _str(r['email']),
    phone: _str(r['phone']),
    role: _enum(Role.values, r['role'], Role.staff),
    active: r['active'] as bool? ?? true,
    userId: r['user_id'] as String?,
  ),
  // People are added through the invite-member function, never inserted directly.
  insert: (m, _) => throw UnsupportedError('Use the invite-member function'),
  patch: (m) => {'name': m.name, 'phone': m.phone, 'role': m.role.name, 'active': m.active},
);

final leadCodec = Codec<Lead>(
  table: 'leads',
  columns: '*, activities(at, body, by_id)',
  fromRow: (r) => Lead(
    id: r['id'] as String,
    name: _str(r['name']),
    company: _str(r['company']),
    phone: _str(r['phone']),
    email: _str(r['email']),
    source: _enum(LeadSource.values, r['source'], LeadSource.other),
    stage: _enum(LeadStage.values, r['stage'], LeadStage.newLead),
    ownerId: r['owner_id'] as String?,
    value: _num(r['value']),
    notes: _str(r['notes']),
    followUp: _parseDate(r['follow_up']),
    history: _timeline(r['activities']),
    createdAt: _parseDate(r['created_at'])!,
    archived: r['archived'] as bool? ?? false,
    customerId: r['customer_id'] as String?,
  ),
  insert: (l, business) => {'id': l.id, 'business_id': business, ...leadPatch(l)},
  patch: leadPatch,
);

Map<String, dynamic> leadPatch(Lead l) => {
  'name': l.name,
  'company': l.company,
  'phone': l.phone,
  'email': l.email,
  'source': l.source.name,
  'stage': l.stage.name,
  'owner_id': l.ownerId,
  'value': l.value,
  'notes': l.notes,
  'follow_up': _date(l.followUp),
  'archived': l.archived,
};

final customerCodec = Codec<Customer>(
  table: 'customers',
  columns: '*, activities(at, body, by_id)',
  fromRow: (r) => Customer(
    id: r['id'] as String,
    name: _str(r['name']),
    company: _str(r['company']),
    phone: _str(r['phone']),
    email: _str(r['email']),
    address: _str(r['address']),
    notes: _str(r['notes']),
    history: _timeline(r['activities']),
    createdAt: _parseDate(r['created_at'])!,
    archived: r['archived'] as bool? ?? false,
    leadId: r['lead_id'] as String?,
    taxId: _str(r['tax_id']),
    stateCode: _str(r['state_code']),
  ),
  insert: (c, business) => {
    'id': c.id,
    'business_id': business,
    'lead_id': c.leadId,
    ...customerPatch(c),
  },
  patch: customerPatch,
);

Map<String, dynamic> customerPatch(Customer c) => {
  'name': c.name,
  'company': c.company,
  'phone': c.phone,
  'email': c.email,
  'address': c.address,
  'notes': c.notes,
  'archived': c.archived,
  'tax_id': c.taxId,
  'state_code': c.stateCode,
};

final projectCodec = Codec<Project>(
  table: 'projects',
  fromRow: (r) => Project(
    id: r['id'] as String,
    customerId: r['customer_id'] as String,
    name: _str(r['name']),
    status: _enum(ProjectStatus.values, r['status'], ProjectStatus.planned),
    ownerId: r['owner_id'] as String?,
    start: _parseDate(r['start_date']),
    end: _parseDate(r['end_date']),
    quotationId: r['quotation_id'] as String?,
    description: _str(r['description']),
    milestones: [
      for (final m in (r['milestones'] as List? ?? const []).cast<Map<String, dynamic>>())
        Milestone(title: _str(m['title']), done: m['done'] == true),
    ],
  ),
  insert: (p, business) => {
    'id': p.id,
    'business_id': business,
    'quotation_id': p.quotationId,
    ...projectPatch(p),
  },
  patch: projectPatch,
);

Map<String, dynamic> projectPatch(Project p) => {
  'customer_id': p.customerId,
  'name': p.name,
  'status': p.status.name,
  'owner_id': p.ownerId,
  'start_date': _date(p.start),
  'end_date': _date(p.end),
  'description': p.description,
  'milestones': [
    for (final m in p.milestones) {'title': m.title, 'done': m.done},
  ],
};

final taskCodec = Codec<Task>(
  table: 'tasks',
  columns: '*, activities(at, body, by_id)',
  fromRow: (r) => Task(
    id: r['id'] as String,
    title: _str(r['title']),
    description: _str(r['description']),
    status: _enum(TaskStatus.values, r['status'], TaskStatus.todo),
    priority: _enum(Priority.values, r['priority'], Priority.medium),
    due: _parseDate(r['due']),
    assigneeId: r['assignee_id'] as String?,
    projectId: r['project_id'] as String?,
    customerId: r['customer_id'] as String?,
    comments: _timeline(r['activities']),
  ),
  insert: (t, business) => {'id': t.id, 'business_id': business, ...taskPatch(t)},
  patch: taskPatch,
);

Map<String, dynamic> taskPatch(Task t) => {
  'title': t.title,
  'description': t.description,
  'status': t.status.name,
  'priority': t.priority.name,
  'due': _date(t.due),
  'assignee_id': t.assigneeId,
  'project_id': t.projectId,
  'customer_id': t.customerId,
};

final quotationCodec = Codec<Quotation>(
  table: 'quotations',
  fromRow: (r) => Quotation(
    id: r['id'] as String,
    number: _str(r['number']),
    customerId: r['customer_id'] as String,
    date: _parseDate(r['date'])!,
    validUntil: _parseDate(r['valid_until'])!,
    items: _items(r['items']),
    discount: _num(r['discount']),
    taxRate: _num(r['tax_rate']),
    terms: _str(r['terms']),
    placeOfSupply: _str(r['place_of_supply']),
    status: _enum(QuotationStatus.values, r['status'], QuotationStatus.draft),
  ),
  insert: (q, business) => {'id': q.id, 'business_id': business, ...quotationPatch(q)},
  patch: quotationPatch,
);

Map<String, dynamic> quotationPatch(Quotation q) => {
  'customer_id': q.customerId,
  'date': _date(q.date),
  'valid_until': _date(q.validUntil),
  'items': _itemsRow(q.items),
  'discount': q.discount,
  'tax_rate': q.taxRate,
  'terms': q.terms,
  'place_of_supply': q.placeOfSupply,
  'status': _quotationStatus(q.status),
};

final invoiceCodec = Codec<Invoice>(
  table: 'invoices',
  fromRow: (r) => Invoice(
    id: r['id'] as String,
    number: _str(r['number']),
    customerId: r['customer_id'] as String,
    quotationId: r['quotation_id'] as String?,
    issueDate: _parseDate(r['issue_date'])!,
    dueDate: _parseDate(r['due_date'])!,
    items: _items(r['items']),
    discount: _num(r['discount']),
    taxRate: _num(r['tax_rate']),
    terms: _str(r['terms']),
    placeOfSupply: _str(r['place_of_supply']),
    status: _enum(InvoiceStatus.values, r['status'], InvoiceStatus.draft),
  ),
  insert: (i, business) => {
    'id': i.id,
    'business_id': business,
    'quotation_id': i.quotationId,
    ...invoicePatch(i),
  },
  patch: invoicePatch,
);

Map<String, dynamic> invoicePatch(Invoice i) => {
  'customer_id': i.customerId,
  'issue_date': _date(i.issueDate),
  'due_date': _date(i.dueDate),
  'items': _itemsRow(i.items),
  'discount': i.discount,
  'tax_rate': i.taxRate,
  'terms': i.terms,
  'place_of_supply': i.placeOfSupply,
  'status': _invoiceStatus(i.status),
};

final paymentCodec = Codec<Payment>(
  table: 'payments',
  fromRow: (r) => Payment(
    id: r['id'] as String,
    invoiceId: r['invoice_id'] as String,
    amount: _num(r['amount']),
    date: _parseDate(r['date'])!,
    method: _enum(PaymentMethod.values, r['method'], PaymentMethod.other),
    note: _str(r['note']),
  ),
  insert: (p, business) => {
    'id': p.id,
    'business_id': business,
    'invoice_id': p.invoiceId,
    'amount': p.amount,
    'date': _date(p.date),
    'method': p.method.name,
    'note': p.note,
  },
  // Payments are recorded or removed, never edited, so the history stays honest.
  patch: (_) => throw UnsupportedError('Payments cannot be edited'),
);

final expenseCodec = Codec<Expense>(
  table: 'expenses',
  fromRow: (r) => Expense(
    id: r['id'] as String,
    title: _str(r['title']),
    amount: _num(r['amount']),
    date: _parseDate(r['date'])!,
    category: _enum(ExpenseCategory.values, r['category'], ExpenseCategory.other),
    vendor: _str(r['vendor']),
    note: _str(r['note']),
    projectId: r['project_id'] as String?,
    byId: r['by_id'] as String?,
  ),
  insert: (e, business) => {'id': e.id, 'business_id': business, ...expensePatch(e)},
  patch: expensePatch,
);

Map<String, dynamic> expensePatch(Expense e) => {
  'title': e.title,
  'amount': e.amount,
  'date': _date(e.date),
  'category': e.category.name,
  'vendor': e.vendor,
  'note': e.note,
  'project_id': e.projectId,
};

final notificationCodec = Codec<AppNotification>(
  table: 'notifications',
  orderBy: 'at',
  fromRow: (r) => AppNotification(
    id: r['id'] as String,
    userId: r['member_id'] as String,
    title: _str(r['title']),
    body: _str(r['body']),
    at: _parseDate(r['at'])!,
    route: r['route'] as String?,
    key: r['key'] as String?,
    read: r['read'] as bool? ?? false,
  ),
  // Alerts are created by the server.
  insert: (n, _) => throw UnsupportedError('Alerts are created by the server'),
  patch: (n) => {'read': n.read},
);

final catalogCodec = Codec<CatalogItem>(
  table: 'catalog_items',
  orderBy: 'name',
  ascending: true,
  fromRow: (r) => CatalogItem(
    id: r['id'] as String,
    name: _str(r['name']),
    description: _str(r['description']),
    rate: _num(r['rate']),
    unit: _str(r['unit']),
    hsn: _str(r['hsn']),
    taxRate: r['tax_rate'] == null ? null : _num(r['tax_rate']),
    archived: r['archived'] as bool? ?? false,
  ),
  insert: (c, business) => {'id': c.id, 'business_id': business, ...catalogPatch(c)},
  patch: catalogPatch,
);

Map<String, dynamic> catalogPatch(CatalogItem c) => {
  'name': c.name,
  'description': c.description,
  'rate': c.rate,
  'unit': c.unit,
  'hsn': c.hsn,
  'tax_rate': c.taxRate,
  'archived': c.archived,
};
