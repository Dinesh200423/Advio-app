import '../domain/entities.dart';
import '../domain/enums.dart';

/// Sample workspace for the demo, dated relative to today so the dashboard always has something due.
class Seed {
  Seed(this.now) : today = DateTime(now.year, now.month, now.day);

  final DateTime now;
  final DateTime today;

  DateTime _d(int days) => today.add(Duration(days: days));

  final members = const [
    Member(
      id: 'm1',
      name: 'Dinesh Kumar',
      email: 'dinesh@orbitstudio.in',
      role: Role.owner,
      phone: '+91 98400 12345',
    ),
    Member(id: 'm2', name: 'Priya Raman', email: 'priya@orbitstudio.in', role: Role.admin),
    Member(id: 'm3', name: 'Arun Prakash', email: 'arun@orbitstudio.in', role: Role.manager),
    Member(id: 'm4', name: 'Kiran Babu', email: 'kiran@orbitstudio.in', role: Role.staff),
  ];

  List<Lead> get leads => [
    Lead(
      id: 'l1',
      name: 'Rahul Menon',
      company: 'Menon Textiles',
      phone: '+91 98765 43210',
      email: 'rahul@menontextiles.in',
      source: LeadSource.website,
      stage: LeadStage.newLead,
      ownerId: 'm3',
      value: 85000,
      notes: 'Wants an online catalogue and WhatsApp ordering.',
      followUp: today,
      createdAt: _d(0).subtract(const Duration(hours: 3)),
    ),
    Lead(
      id: 'l2',
      name: 'Sneha Iyer',
      company: 'Bloom Bakery',
      phone: '+91 99620 11223',
      source: LeadSource.instagram,
      stage: LeadStage.contacted,
      ownerId: 'm3',
      value: 45000,
      followUp: today,
      createdAt: _d(-2),
      history: [
        Interaction(at: _d(-1), text: 'Called. Wants a menu site with online orders.', byId: 'm3'),
      ],
    ),
    Lead(
      id: 'l3',
      name: 'Vikram Shah',
      company: 'Shah Logistics',
      phone: '+91 98200 77889',
      email: 'vikram@shahlogistics.com',
      source: LeadSource.referral,
      stage: LeadStage.proposal,
      ownerId: 'm1',
      value: 240000,
      followUp: _d(2),
      createdAt: _d(-9),
    ),
    Lead(
      id: 'l4',
      name: 'Anita Desai',
      company: 'Desai Interiors',
      phone: '+91 97910 33445',
      source: LeadSource.googleMaps,
      stage: LeadStage.followUp,
      ownerId: 'm2',
      value: 60000,
      followUp: _d(-1),
      createdAt: _d(-6),
    ),
    Lead(
      id: 'l5',
      name: 'Farhan Ali',
      phone: '+91 98410 99887',
      source: LeadSource.upwork,
      stage: LeadStage.negotiation,
      ownerId: 'm1',
      value: 120000,
      followUp: _d(1),
      createdAt: _d(-14),
    ),
    Lead(
      id: 'l6',
      name: 'Lakshmi Narayan',
      company: 'Sri Sai Clinic',
      phone: '+91 94440 55667',
      source: LeadSource.whatsapp,
      stage: LeadStage.newLead,
      value: 30000,
      createdAt: _d(-1),
    ),
    Lead(
      id: 'l7',
      name: 'Tom Becker',
      company: 'Becker Outdoors',
      email: 'tom@beckeroutdoors.com',
      source: LeadSource.fiverr,
      stage: LeadStage.lost,
      ownerId: 'm3',
      value: 70000,
      createdAt: _d(-20),
    ),
    Lead(
      id: 'l8',
      name: 'Divya Krishnan',
      company: 'Kreative Kids',
      phone: '+91 98840 22110',
      source: LeadSource.referral,
      stage: LeadStage.won,
      ownerId: 'm1',
      value: 95000,
      createdAt: _d(-30),
      customerId: 'c1',
    ),
  ];

  List<Customer> get customers => [
    Customer(
      id: 'c1',
      name: 'Divya Krishnan',
      stateCode: '33',
      company: 'Kreative Kids',
      phone: '+91 98840 22110',
      email: 'divya@kreativekids.in',
      address: 'Adyar, Chennai',
      createdAt: _d(-28),
      leadId: 'l8',
      history: [
        Interaction(at: _d(-3), text: 'Shared the homepage design for approval', byId: 'm3'),
        Interaction(at: _d(-12), text: 'Kick-off call. Launch planned in five weeks.', byId: 'm1'),
      ],
    ),
    Customer(
      id: 'c2',
      name: 'Suresh Pillai',
      stateCode: '33',
      company: 'Pillai Traders',
      phone: '+91 98430 11002',
      email: 'suresh@pillaitraders.in',
      address: 'T Nagar, Chennai',
      createdAt: _d(-75),
    ),
    Customer(
      id: 'c3',
      name: 'Meera Joshi',
      stateCode: '27',
      company: 'Joshi Studio',
      phone: '+91 99400 88776',
      email: 'meera@joshistudio.com',
      createdAt: _d(-120),
    ),
    Customer(
      id: 'c4',
      name: 'Ganesh Rao',
      stateCode: '33',
      company: 'Rao Foods',
      phone: '+91 98410 66554',
      address: 'Velachery, Chennai',
      createdAt: _d(-45),
    ),
  ];

  List<Project> get projects => [
    Project(
      id: 'p1',
      customerId: 'c1',
      name: 'Kreative Kids website',
      status: ProjectStatus.active,
      ownerId: 'm3',
      start: _d(-20),
      end: _d(15),
      description: 'Marketing site with class booking.',
      milestones: const [
        Milestone(title: 'Design approved', done: true),
        Milestone(title: 'Pages built', done: true),
        Milestone(title: 'Booking flow'),
        Milestone(title: 'Launch'),
      ],
    ),
    Project(
      id: 'p2',
      customerId: 'c2',
      name: 'Pillai Traders billing app',
      status: ProjectStatus.active,
      ownerId: 'm1',
      start: _d(-50),
      end: _d(-3),
      description: 'Stock and billing for the shop.',
      milestones: const [
        Milestone(title: 'Requirements', done: true),
        Milestone(title: 'Prototype', done: true),
        Milestone(title: 'Handover'),
      ],
    ),
    Project(
      id: 'p3',
      customerId: 'c3',
      name: 'Joshi Studio brand refresh',
      status: ProjectStatus.completed,
      ownerId: 'm2',
      start: _d(-110),
      end: _d(-60),
    ),
  ];

  List<Task> get tasks => [
    Task(
      id: 't1',
      title: 'Call Rahul Menon about the catalogue',
      priority: Priority.high,
      due: today,
      assigneeId: 'm3',
      customerId: null,
    ),
    Task(
      id: 't2',
      title: 'Send Bloom Bakery menu samples',
      priority: Priority.medium,
      due: today,
      assigneeId: 'm3',
    ),
    Task(
      id: 't3',
      title: 'Booking flow for Kreative Kids',
      status: TaskStatus.inProgress,
      priority: Priority.high,
      due: _d(4),
      assigneeId: 'm4',
      projectId: 'p1',
      customerId: 'c1',
    ),
    Task(
      id: 't4',
      title: 'Collect final feedback from Pillai Traders',
      priority: Priority.high,
      due: _d(-2),
      assigneeId: 'm1',
      projectId: 'p2',
      customerId: 'c2',
    ),
    Task(
      id: 't5',
      title: 'Renew domain for Rao Foods',
      priority: Priority.low,
      due: _d(6),
      assigneeId: 'm2',
      customerId: 'c4',
    ),
    Task(
      id: 't6',
      title: 'Write case study for Joshi Studio',
      status: TaskStatus.completed,
      due: _d(-8),
      assigneeId: 'm2',
      projectId: 'p3',
      customerId: 'c3',
    ),
    Task(
      id: 't7',
      title: 'Prepare proposal for Shah Logistics',
      status: TaskStatus.inProgress,
      priority: Priority.high,
      due: _d(1),
      assigneeId: 'm1',
    ),
  ];

  List<Quotation> get quotations => [
    Quotation(
      id: 'q1',
      number: 'QT-0003',
      customerId: 'c4',
      date: _d(-4),
      validUntil: _d(10),
      status: QuotationStatus.sent,
      taxRate: 18,
      items: const [
        LineItem(description: 'Website redesign', rate: 55000),
        LineItem(description: 'Content migration', quantity: 2, rate: 4000),
      ],
    ),
    Quotation(
      id: 'q2',
      number: 'QT-0002',
      customerId: 'c1',
      date: _d(-32),
      validUntil: _d(-2),
      status: QuotationStatus.accepted,
      taxRate: 18,
      items: const [
        LineItem(description: 'Marketing website', rate: 80000),
        LineItem(description: 'Class booking module', rate: 15000),
      ],
    ),
    Quotation(
      id: 'q3',
      number: 'QT-0001',
      customerId: 'c3',
      date: _d(-125),
      validUntil: _d(-110),
      status: QuotationStatus.sent,
      items: const [LineItem(description: 'Logo and brand kit', rate: 40000)],
    ),
  ];

  List<Invoice> get invoices => [
    Invoice(
      id: 'i1',
      number: 'INV-0004',
      customerId: 'c1',
      quotationId: 'q2',
      issueDate: _d(-20),
      dueDate: _d(-5),
      status: InvoiceStatus.issued,
      taxRate: 18,
      items: const [LineItem(description: 'Advance, 50%', rate: 47500)],
    ),
    Invoice(
      id: 'i2',
      number: 'INV-0003',
      customerId: 'c2',
      issueDate: _d(-12),
      dueDate: _d(3),
      status: InvoiceStatus.issued,
      taxRate: 18,
      items: const [LineItem(description: 'Billing app, milestone 2', rate: 60000)],
    ),
    Invoice(
      id: 'i3',
      number: 'INV-0002',
      customerId: 'c3',
      issueDate: _d(-70),
      dueDate: _d(-55),
      status: InvoiceStatus.issued,
      items: const [LineItem(description: 'Brand refresh', rate: 40000)],
    ),
    Invoice(
      id: 'i4',
      number: 'INV-0005',
      customerId: 'c4',
      issueDate: _d(-1),
      dueDate: _d(14),
      status: InvoiceStatus.draft,
      taxRate: 18,
      items: const [LineItem(description: 'Hosting setup', rate: 6000)],
    ),
  ];

  List<CatalogItem> get catalog => const [
    CatalogItem(
      id: 'k1',
      name: 'Business website',
      description: 'Up to 5 pages, mobile friendly',
      rate: 45000,
      unit: 'project',
      hsn: '998314',
    ),
    CatalogItem(id: 'k2', name: 'Logo and brand kit', rate: 15000, unit: 'project', hsn: '998391'),
    CatalogItem(id: 'k3', name: 'Website care plan', rate: 2500, unit: 'month', hsn: '998313'),
    CatalogItem(id: 'k4', name: 'Domain and hosting', rate: 6000, unit: 'year', hsn: '998315'),
  ];

  List<Expense> get expenses => [
    Expense(
      id: 'x1',
      title: 'Figma team plan',
      amount: 3600,
      date: _d(-3),
      category: ExpenseCategory.software,
      vendor: 'Figma',
      byId: 'm1',
    ),
    Expense(
      id: 'x2',
      title: 'Domain renewals',
      amount: 2400,
      date: _d(-9),
      category: ExpenseCategory.hosting,
      vendor: 'GoDaddy',
      projectId: 'p1',
      byId: 'm2',
    ),
    Expense(
      id: 'x3',
      title: 'Freelance photographer',
      amount: 8000,
      date: _d(-20),
      category: ExpenseCategory.contractor,
      note: 'Product shoot for the Pillai Traders catalogue',
      byId: 'm1',
    ),
    Expense(
      id: 'x4',
      title: 'Instagram ads',
      amount: 5000,
      date: _d(-45),
      category: ExpenseCategory.advertising,
      vendor: 'Meta',
      byId: 'm3',
    ),
  ];

  List<Payment> get payments => [
    Payment(
      id: 'pay1',
      invoiceId: 'i1',
      amount: 25000,
      date: _d(-10),
      method: PaymentMethod.upi,
      note: 'Part payment',
    ),
    Payment(id: 'pay2', invoiceId: 'i3', amount: 40000, date: _d(-52), method: PaymentMethod.bank),
    Payment(id: 'pay3', invoiceId: 'i2', amount: 20000, date: _d(-2), method: PaymentMethod.upi),
  ];

  List<AppNotification> get notifications => [
    AppNotification(
      id: 'n1',
      userId: 'm1',
      key: 'lead-assigned:l1',
      title: 'New lead from your website',
      body: 'Rahul Menon, Menon Textiles',
      at: now.subtract(const Duration(hours: 3)),
      route: '/leads/l1',
    ),
    AppNotification(
      id: 'n2',
      userId: 'm1',
      key: 'invoice-overdue:i1',
      title: 'Invoice INV-0004 is overdue',
      body: 'Kreative Kids has an unpaid balance',
      at: now.subtract(const Duration(days: 1)),
      route: '/billing/invoices/i1',
    ),
  ];
}
