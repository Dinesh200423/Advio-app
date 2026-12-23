enum Role {
  owner('Owner'),
  admin('Admin'),
  manager('Manager'),
  staff('Staff');

  const Role(this.label);
  final String label;
}

enum LeadStage {
  newLead('New'),
  contacted('Contacted'),
  followUp('Follow-up'),
  proposal('Proposal'),
  negotiation('Negotiation'),
  won('Won'),
  lost('Lost');

  const LeadStage(this.label);
  final String label;
  bool get isOpen => this != won && this != lost;
}

enum LeadSource {
  website('Website'),
  referral('Referral'),
  instagram('Instagram'),
  whatsapp('WhatsApp'),
  googleMaps('Google Maps'),
  upwork('Upwork'),
  fiverr('Fiverr'),
  other('Other');

  const LeadSource(this.label);
  final String label;
}

enum TaskStatus {
  todo('To do'),
  inProgress('In progress'),
  completed('Completed');

  const TaskStatus(this.label);
  final String label;
}

enum Priority {
  low('Low'),
  medium('Medium'),
  high('High');

  const Priority(this.label);
  final String label;
}

enum ProjectStatus {
  planned('Planned'),
  active('Active'),
  onHold('On hold'),
  completed('Completed');

  const ProjectStatus(this.label);
  final String label;
}

enum QuotationStatus {
  draft('Draft'),
  sent('Sent'),
  accepted('Accepted'),
  rejected('Rejected'),
  expired('Expired');

  const QuotationStatus(this.label);
  final String label;
}

enum InvoiceStatus {
  draft('Draft'),
  issued('Issued'),
  partiallyPaid('Partially paid'),
  paid('Paid'),
  overdue('Overdue'),
  cancelled('Cancelled');

  const InvoiceStatus(this.label);
  final String label;
}

enum PaymentMethod {
  cash('Cash'),
  upi('UPI'),
  bank('Bank transfer'),
  card('Card'),
  cheque('Cheque'),
  other('Other');

  const PaymentMethod(this.label);
  final String label;
}

enum SubscriptionState {
  trialing('Trial'),
  active('Active'),
  pastDue('Payment overdue'),
  expired('Expired'),
  cancelled('Cancelled'),
  suspended('Suspended');

  const SubscriptionState(this.label);
  final String label;
}

enum ExpenseCategory {
  software('Software and tools'),
  hosting('Hosting and domains'),
  advertising('Advertising'),
  travel('Travel'),
  contractor('Contractors'),
  equipment('Equipment'),
  office('Office and utilities'),
  other('Other');

  const ExpenseCategory(this.label);
  final String label;
}
