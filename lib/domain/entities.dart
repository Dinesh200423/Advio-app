import 'enums.dart';
import 'tax.dart';

class Business {
  const Business({
    required this.name,
    required this.type,
    this.currency = 'INR',
    this.timezone = 'Asia/Kolkata',
    this.email = '',
    this.phone = '',
    this.address = '',
    this.taxLabel = 'GST',
    this.taxRate = 0,
    this.quotePrefix = 'QT',
    this.invoicePrefix = 'INV',
    this.terms = '',
    this.taxId = '',
    this.paymentDetails = '',
    this.logoPath,
    this.stateCode = '',
  });

  final String name;
  final String type;
  final String currency;
  final String timezone;
  final String email;
  final String phone;
  final String address;
  final String taxLabel;
  final double taxRate;
  final String quotePrefix;
  final String invoicePrefix;
  final String terms;

  /// Tax registration number printed on documents, such as the GSTIN in India. Blank if not registered.
  final String taxId;

  /// Where customers should pay (UPI id, bank account), printed on invoices.
  final String paymentDetails;

  /// Where the logo file is kept on the server. Null when there is no logo.
  final String? logoPath;

  /// GST state code (like 33 for Tamil Nadu). Decides CGST + SGST or IGST on a bill.
  final String stateCode;

  Business copyWith({
    String? name,
    String? type,
    String? currency,
    String? timezone,
    String? email,
    String? phone,
    String? address,
    String? taxLabel,
    double? taxRate,
    String? quotePrefix,
    String? invoicePrefix,
    String? terms,
    String? taxId,
    String? paymentDetails,
    String? logoPath,
    String? stateCode,
    bool clearLogo = false,
  }) => Business(
    name: name ?? this.name,
    type: type ?? this.type,
    currency: currency ?? this.currency,
    timezone: timezone ?? this.timezone,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    taxLabel: taxLabel ?? this.taxLabel,
    taxRate: taxRate ?? this.taxRate,
    quotePrefix: quotePrefix ?? this.quotePrefix,
    invoicePrefix: invoicePrefix ?? this.invoicePrefix,
    terms: terms ?? this.terms,
    taxId: taxId ?? this.taxId,
    paymentDetails: paymentDetails ?? this.paymentDetails,
    logoPath: clearLogo ? null : (logoPath ?? this.logoPath),
    stateCode: stateCode ?? this.stateCode,
  );
}

class Member {
  const Member({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.active = true,
    this.userId,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final Role role;
  final bool active;

  /// The login linked to this person, once they have signed in. Null for invited people.
  final String? userId;

  String get firstName => name.split(' ').first;

  Member copyWith({String? name, String? email, String? phone, Role? role, bool? active}) => Member(
    id: id,
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    role: role ?? this.role,
    active: active ?? this.active,
    userId: userId,
  );
}

class Subscription {
  const Subscription({required this.state, required this.trialEndsAt, this.renewsAt});

  final SubscriptionState state;
  final DateTime trialEndsAt;
  final DateTime? renewsAt;

  /// Whole days left in the trial, never negative.
  int trialDaysLeft(DateTime now) {
    final days = trialEndsAt.difference(now).inHours / 24;
    return days <= 0 ? 0 : days.ceil();
  }

  Subscription copyWith({SubscriptionState? state, DateTime? trialEndsAt, DateTime? renewsAt}) =>
      Subscription(
        state: state ?? this.state,
        trialEndsAt: trialEndsAt ?? this.trialEndsAt,
        renewsAt: renewsAt ?? this.renewsAt,
      );

  /// Whether the workspace is closed to everyone until the owner subscribes. The data is never deleted.
  /// A cancelled plan keeps working until the period that was already paid for runs out.
  bool isLocked(DateTime now) => switch (state) {
    SubscriptionState.active || SubscriptionState.pastDue => false,
    SubscriptionState.trialing => !trialEndsAt.isAfter(now),
    SubscriptionState.cancelled => renewsAt == null || !renewsAt!.isAfter(now),
    _ => true,
  };
}

class Interaction {
  const Interaction({required this.at, required this.text, required this.byId});
  final DateTime at;
  final String text;
  final String byId;
}

class Lead {
  const Lead({
    required this.id,
    required this.name,
    required this.source,
    required this.createdAt,
    this.company = '',
    this.phone = '',
    this.email = '',
    this.stage = LeadStage.newLead,
    this.ownerId,
    this.value = 0,
    this.notes = '',
    this.followUp,
    this.history = const [],
    this.archived = false,
    this.customerId,
  });

  final String id;
  final String name;
  final String company;
  final String phone;
  final String email;
  final LeadSource source;
  final LeadStage stage;
  final String? ownerId;
  final double value;
  final String notes;
  final DateTime? followUp;
  final List<Interaction> history;
  final DateTime createdAt;
  final bool archived;
  final String? customerId;

  String get displayName => company.isEmpty ? name : '$name, $company';

  Lead copyWith({
    String? name,
    String? company,
    String? phone,
    String? email,
    LeadSource? source,
    LeadStage? stage,
    String? ownerId,
    double? value,
    String? notes,
    DateTime? followUp,
    bool clearFollowUp = false,
    List<Interaction>? history,
    bool? archived,
    String? customerId,
  }) => Lead(
    id: id,
    name: name ?? this.name,
    company: company ?? this.company,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    source: source ?? this.source,
    stage: stage ?? this.stage,
    ownerId: ownerId ?? this.ownerId,
    value: value ?? this.value,
    notes: notes ?? this.notes,
    followUp: clearFollowUp ? null : (followUp ?? this.followUp),
    history: history ?? this.history,
    createdAt: createdAt,
    archived: archived ?? this.archived,
    customerId: customerId ?? this.customerId,
  );
}

class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.createdAt,
    this.company = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.notes = '',
    this.archived = false,
    this.leadId,
    this.history = const [],
    this.taxId = '',
    this.stateCode = '',
  });

  final String id;
  final String name;
  final String company;
  final String phone;
  final String email;
  final String address;
  final String notes;
  final List<Interaction> history;
  final DateTime createdAt;
  final bool archived;
  final String? leadId;

  /// The customer's own tax number (GSTIN), shown on invoices to businesses.
  final String taxId;

  /// GST state code of the customer, used as the place of supply on new bills.
  final String stateCode;

  String get displayName => company.isEmpty ? name : company;

  Customer copyWith({
    String? name,
    String? company,
    String? phone,
    String? email,
    String? address,
    String? notes,
    List<Interaction>? history,
    bool? archived,
    String? taxId,
    String? stateCode,
  }) => Customer(
    id: id,
    name: name ?? this.name,
    company: company ?? this.company,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    address: address ?? this.address,
    notes: notes ?? this.notes,
    history: history ?? this.history,
    createdAt: createdAt,
    archived: archived ?? this.archived,
    leadId: leadId,
    taxId: taxId ?? this.taxId,
    stateCode: stateCode ?? this.stateCode,
  );
}

class Milestone {
  const Milestone({required this.title, this.done = false});
  final String title;
  final bool done;
}

class Project {
  const Project({
    required this.id,
    required this.customerId,
    required this.name,
    this.status = ProjectStatus.planned,
    this.ownerId,
    this.start,
    this.end,
    this.quotationId,
    this.description = '',
    this.milestones = const [],
  });

  final String id;
  final String customerId;
  final String name;
  final ProjectStatus status;
  final String? ownerId;
  final DateTime? start;
  final DateTime? end;
  final String? quotationId;
  final String description;
  final List<Milestone> milestones;

  Project copyWith({
    String? name,
    ProjectStatus? status,
    String? ownerId,
    DateTime? start,
    DateTime? end,
    String? description,
    List<Milestone>? milestones,
  }) => Project(
    id: id,
    customerId: customerId,
    name: name ?? this.name,
    status: status ?? this.status,
    ownerId: ownerId ?? this.ownerId,
    start: start ?? this.start,
    end: end ?? this.end,
    quotationId: quotationId,
    description: description ?? this.description,
    milestones: milestones ?? this.milestones,
  );
}

class Task {
  const Task({
    required this.id,
    required this.title,
    this.description = '',
    this.status = TaskStatus.todo,
    this.priority = Priority.medium,
    this.due,
    this.assigneeId,
    this.projectId,
    this.customerId,
    this.comments = const [],
  });

  final String id;
  final String title;
  final String description;
  final TaskStatus status;
  final Priority priority;
  final DateTime? due;
  final String? assigneeId;
  final String? projectId;
  final String? customerId;
  final List<Interaction> comments;

  bool isOverdue(DateTime now) =>
      status != TaskStatus.completed &&
      due != null &&
      due!.isBefore(DateTime(now.year, now.month, now.day));

  Task copyWith({
    String? title,
    String? description,
    TaskStatus? status,
    Priority? priority,
    DateTime? due,
    String? assigneeId,
    String? projectId,
    String? customerId,
    List<Interaction>? comments,
  }) => Task(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    status: status ?? this.status,
    priority: priority ?? this.priority,
    due: due ?? this.due,
    assigneeId: assigneeId ?? this.assigneeId,
    projectId: projectId ?? this.projectId,
    customerId: customerId ?? this.customerId,
    comments: comments ?? this.comments,
  );
}

class LineItem {
  const LineItem({
    required this.description,
    this.quantity = 1,
    this.rate = 0,
    this.hsn = '',
    this.taxRate,
  });
  final String description;
  final double quantity;
  final double rate;

  /// HSN (goods) or SAC (services) code. Blank if not given.
  final String hsn;

  /// This line's own tax rate. Null means "use the document's rate".
  final double? taxRate;

  double get amount => quantity * rate;
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

/// Subtotal, discount, tax and total for a list of line items. Quotations and invoices share it.
///
/// The discount is shared across the lines in proportion to their amounts, then each line is taxed
/// at its own rate (or [taxRate], the document's rate, if it has none). The database does the same sum.
class Totals {
  Totals(this.items, this.discount, this.taxRate)
    : subtotal = items.fold(0, (sum, i) => sum + i.amount) {
    final taxable = (subtotal - discount).clamp(0, double.infinity).toDouble();
    final keep = subtotal > 0 ? taxable / subtotal : 0;
    final full = items.fold<double>(0, (s, i) => s + i.amount * (i.taxRate ?? taxRate) / 100);
    tax = _round2(full * keep);
    total = taxable + tax;
  }

  final List<LineItem> items;
  final double subtotal;
  final double discount;

  /// The document's own rate, used for lines that have no rate of their own.
  final double taxRate;
  late final double tax;
  late final double total;

  /// The single rate every taxed line uses, or null if lines differ (or nothing is taxed).
  double? get uniformRate {
    final rates = {for (final i in items) i.taxRate ?? taxRate};
    return rates.length == 1 && rates.first > 0 ? rates.first : null;
  }

  /// CGST and SGST are half each (SGST takes the odd paisa); IGST is the whole tax.
  double cgst(TaxMode m) => m == TaxMode.intra ? _round2(tax / 2) : 0;
  double sgst(TaxMode m) => m == TaxMode.intra ? tax - cgst(m) : 0;
  double igst(TaxMode m) => m == TaxMode.inter ? tax : 0;
}

class Quotation {
  const Quotation({
    required this.id,
    required this.number,
    required this.customerId,
    required this.date,
    required this.validUntil,
    this.items = const [],
    this.discount = 0,
    this.taxRate = 0,
    this.terms = '',
    this.placeOfSupply = '',
    this.status = QuotationStatus.draft,
  });

  final String id;
  final String number;
  final String customerId;
  final DateTime date;
  final DateTime validUntil;
  final List<LineItem> items;
  final double discount;
  final double taxRate;
  final String terms;

  /// GST state code of where the sale is made (usually the customer's state).
  final String placeOfSupply;
  final QuotationStatus status;

  Totals get totals => Totals(items, discount, taxRate);

  /// A sent quotation past its validity date counts as expired.
  QuotationStatus effectiveStatus(DateTime now) =>
      status == QuotationStatus.sent && validUntil.isBefore(DateTime(now.year, now.month, now.day))
      ? QuotationStatus.expired
      : status;

  Quotation copyWith({
    DateTime? date,
    DateTime? validUntil,
    List<LineItem>? items,
    double? discount,
    double? taxRate,
    String? terms,
    String? placeOfSupply,
    QuotationStatus? status,
  }) => Quotation(
    id: id,
    number: number,
    customerId: customerId,
    date: date ?? this.date,
    validUntil: validUntil ?? this.validUntil,
    items: items ?? this.items,
    discount: discount ?? this.discount,
    taxRate: taxRate ?? this.taxRate,
    terms: terms ?? this.terms,
    placeOfSupply: placeOfSupply ?? this.placeOfSupply,
    status: status ?? this.status,
  );
}

class Invoice {
  const Invoice({
    required this.id,
    required this.number,
    required this.customerId,
    required this.issueDate,
    required this.dueDate,
    this.quotationId,
    this.items = const [],
    this.discount = 0,
    this.taxRate = 0,
    this.terms = '',
    this.placeOfSupply = '',
    this.status = InvoiceStatus.draft,
  });

  final String id;
  final String number;
  final String customerId;
  final String? quotationId;
  final DateTime issueDate;
  final DateTime dueDate;
  final List<LineItem> items;
  final double discount;
  final double taxRate;
  final String terms;

  /// GST state code of where the sale is made (usually the customer's state).
  final String placeOfSupply;
  final InvoiceStatus status;

  Totals get totals => Totals(items, discount, taxRate);

  /// Paid, partially paid and overdue follow from the payments and the due date, so they are worked out here rather than stored.
  InvoiceStatus effectiveStatus(double paid, DateTime now) {
    if (status == InvoiceStatus.draft || status == InvoiceStatus.cancelled) return status;
    final total = totals.total;
    if (total > 0 && paid >= total) return InvoiceStatus.paid;
    final today = DateTime(now.year, now.month, now.day);
    if (dueDate.isBefore(today)) return InvoiceStatus.overdue;
    return paid > 0 ? InvoiceStatus.partiallyPaid : InvoiceStatus.issued;
  }

  Invoice copyWith({
    DateTime? issueDate,
    DateTime? dueDate,
    List<LineItem>? items,
    double? discount,
    double? taxRate,
    String? terms,
    String? placeOfSupply,
    InvoiceStatus? status,
  }) => Invoice(
    id: id,
    number: number,
    customerId: customerId,
    quotationId: quotationId,
    issueDate: issueDate ?? this.issueDate,
    dueDate: dueDate ?? this.dueDate,
    items: items ?? this.items,
    discount: discount ?? this.discount,
    taxRate: taxRate ?? this.taxRate,
    terms: terms ?? this.terms,
    placeOfSupply: placeOfSupply ?? this.placeOfSupply,
    status: status ?? this.status,
  );
}

class Payment {
  const Payment({
    required this.id,
    required this.invoiceId,
    required this.amount,
    required this.date,
    this.method = PaymentMethod.upi,
    this.note = '',
  });
  final String id;
  final String invoiceId;
  final double amount;
  final DateTime date;
  final PaymentMethod method;
  final String note;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.at,
    this.route,
    this.key,
    this.read = false,
  });
  final String id;

  /// Who the alert is for. Each person only ever sees their own.
  final String userId;
  final String title;
  final String body;
  final DateTime at;
  final String? route;

  /// Identifies what the alert is about, so the same event never alerts the same person twice.
  final String? key;
  final bool read;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    userId: userId,
    title: title,
    body: body,
    at: at,
    route: route,
    key: key,
    read: read ?? this.read,
  );
}

class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.amount,
    required this.date,
    this.category = ExpenseCategory.other,
    this.vendor = '',
    this.note = '',
    this.projectId,
    this.byId,
  });

  final String id;
  final String title;
  final double amount;
  final DateTime date;
  final ExpenseCategory category;
  final String vendor;
  final String note;
  final String? projectId;
  final String? byId;

  Expense copyWith({
    String? title,
    double? amount,
    DateTime? date,
    ExpenseCategory? category,
    String? vendor,
    String? note,
    String? projectId,
    bool clearProject = false,
  }) => Expense(
    id: id,
    title: title ?? this.title,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    category: category ?? this.category,
    vendor: vendor ?? this.vendor,
    note: note ?? this.note,
    projectId: clearProject ? null : (projectId ?? this.projectId),
    byId: byId,
  );
}

/// Something the business sells, saved once so it can be picked onto quotations and invoices.
class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.name,
    this.description = '',
    this.rate = 0,
    this.unit = '',
    this.hsn = '',
    this.taxRate,
    this.archived = false,
  });

  final String id;
  final String name;
  final String description;
  final double rate;

  /// What the rate is per, such as "hour" or "month". Blank if it is a one-off.
  final String unit;
  final String hsn;

  /// Its own tax rate. Null means "use the document's rate".
  final double? taxRate;
  final bool archived;

  /// The line this item becomes on a bill.
  LineItem toLine() => LineItem(
    description: description.isEmpty ? name : '$name - $description',
    rate: rate,
    hsn: hsn,
    taxRate: taxRate,
  );

  CatalogItem copyWith({
    String? name,
    String? description,
    double? rate,
    String? unit,
    String? hsn,
    double? taxRate,
    bool clearTax = false,
    bool? archived,
  }) => CatalogItem(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    rate: rate ?? this.rate,
    unit: unit ?? this.unit,
    hsn: hsn ?? this.hsn,
    taxRate: clearTax ? null : (taxRate ?? this.taxRate),
    archived: archived ?? this.archived,
  );
}
