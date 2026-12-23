import '../../domain/entities.dart';
import '../../ui/contact.dart';

class DuplicateMatch {
  const DuplicateMatch({required this.label, required this.reason, required this.route});
  final String label;
  final String reason;
  final String route;
}

/// Looks for an existing lead or customer with the same phone number or email.
/// Numbers are compared by their last ten digits, so "+91 98765 43210" matches "9876543210".
List<DuplicateMatch> findDuplicates({
  required String phone,
  required String email,
  required List<Lead> leads,
  required List<Customer> customers,
  String? ignoreLeadId,
  String? ignoreCustomerId,
}) {
  final key = phoneKey(phone);
  final mail = email.trim().toLowerCase();
  final matches = <DuplicateMatch>[];

  String? reason(String otherPhone, String otherEmail) {
    if (key.length >= 7 && phoneKey(otherPhone) == key) return 'same phone number';
    if (mail.isNotEmpty && otherEmail.trim().toLowerCase() == mail) return 'same email';
    return null;
  }

  for (final l in leads) {
    if (l.id == ignoreLeadId) continue;
    final why = reason(l.phone, l.email);
    if (why != null) {
      matches.add(
        DuplicateMatch(label: 'Lead: ${l.displayName}', reason: why, route: '/leads/${l.id}'),
      );
    }
  }
  for (final c in customers) {
    if (c.id == ignoreCustomerId) continue;
    final why = reason(c.phone, c.email);
    if (why != null) {
      matches.add(
        DuplicateMatch(
          label: 'Customer: ${c.displayName}',
          reason: why,
          route: '/customers/${c.id}',
        ),
      );
    }
  }
  return matches;
}
