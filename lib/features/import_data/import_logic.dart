import '../../data/ids.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../domain/tax.dart';
import '../../ui/contact.dart' show phoneKey;
import '../leads/duplicates.dart';

enum ImportTarget {
  customers('Customers'),
  leads('Leads');

  const ImportTarget(this.label);
  final String label;
}

enum ImportField {
  name('Name'),
  company('Company'),
  phone('Phone'),
  email('Email'),
  address('Address'),
  taxId('GSTIN / tax number'),
  source('Source'),
  value('Value'),
  notes('Notes');

  const ImportField(this.label);
  final String label;
}

/// The columns each kind of record can take.
List<ImportField> fieldsFor(ImportTarget t) => switch (t) {
  ImportTarget.customers => [
    ImportField.name,
    ImportField.company,
    ImportField.phone,
    ImportField.email,
    ImportField.address,
    ImportField.taxId,
    ImportField.notes,
  ],
  ImportTarget.leads => [
    ImportField.name,
    ImportField.company,
    ImportField.phone,
    ImportField.email,
    ImportField.source,
    ImportField.value,
    ImportField.notes,
  ],
};

const maxImportRows = 500;

String _key(String header) => header.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

const _synonyms = <ImportField, Set<String>>{
  ImportField.name: {
    'name',
    'fullname',
    'contact',
    'contactname',
    'contactperson',
    'customername',
    'clientname',
    'leadname',
    'person',
    'customer',
    'client',
  },
  ImportField.company: {
    'company',
    'companyname',
    'business',
    'businessname',
    'organisation',
    'organization',
    'firm',
  },
  ImportField.phone: {
    'phone',
    'phonenumber',
    'mobile',
    'mobilenumber',
    'mobileno',
    'contactnumber',
    'whatsapp',
    'cell',
    'tel',
    'telephone',
  },
  ImportField.email: {'email', 'emailid', 'emailaddress', 'mail'},
  ImportField.address: {'address', 'location', 'billingaddress'},
  ImportField.taxId: {
    'gstin',
    'gst',
    'gstnumber',
    'gstno',
    'taxid',
    'taxnumber',
    'vat',
    'vatnumber',
  },
  ImportField.source: {'source', 'leadsource', 'channel'},
  ImportField.value: {'value', 'amount', 'budget', 'dealvalue', 'estimatedvalue'},
  ImportField.notes: {'notes', 'note', 'remarks', 'comments', 'comment'},
};

/// Guesses what each column holds from its heading. The first column that fits a field gets it;
/// anything unrecognised stays null (skipped) for the person to set.
List<ImportField?> guessMapping(List<String> headers, ImportTarget target) {
  final allowed = fieldsFor(target).toSet();
  final taken = <ImportField>{};
  return [
    for (final h in headers)
      () {
        final k = _key(h);
        for (final e in _synonyms.entries) {
          if (allowed.contains(e.key) && !taken.contains(e.key) && e.value.contains(k)) {
            taken.add(e.key);
            return e.key;
          }
        }
        return null;
      }(),
  ];
}

class SkippedRow {
  const SkippedRow(this.rowNumber, this.reason);

  /// The row as numbered in the file, counting the heading row as 1.
  final int rowNumber;
  final String reason;
}

class ImportPlan {
  const ImportPlan(this.customers, this.leads, this.skipped);
  final List<Customer> customers;
  final List<Lead> leads;
  final List<SkippedRow> skipped;
  int get ready => customers.length + leads.length;
}

final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

LeadSource _source(String text) {
  final t = _key(text);
  for (final s in LeadSource.values) {
    if (_key(s.label) == t) return s;
  }
  return LeadSource.other;
}

double _amount(String text) => double.tryParse(text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;

/// Turns file rows into records, and says why each skipped row was left out. Nothing is saved here.
ImportPlan planImport({
  required List<List<String>> rows,
  required List<ImportField?> mapping,
  required ImportTarget target,
  required List<Lead> existingLeads,
  required List<Customer> existingCustomers,
  required DateTime now,
  String? ownerId,
}) {
  final customers = <Customer>[];
  final leads = <Lead>[];
  final skipped = <SkippedRow>[];
  final seenPhones = <String>{};
  final seenEmails = <String>{};

  String cell(List<String> row, ImportField f) {
    final i = mapping.indexOf(f);
    return i < 0 || i >= row.length ? '' : row[i].trim();
  }

  for (var n = 0; n < rows.length; n++) {
    final row = rows[n];
    final number = n + 2; // the heading is row 1
    if (n >= maxImportRows) {
      skipped.add(
        SkippedRow(number, 'Over the $maxImportRows-row limit. Import the rest in another file.'),
      );
      continue;
    }
    final company = cell(row, ImportField.company);
    var name = cell(row, ImportField.name);
    if (name.isEmpty) name = company;
    final phone = cell(row, ImportField.phone);
    final email = cell(row, ImportField.email);
    final taxId = cleanTaxId(cell(row, ImportField.taxId));

    if (name.isEmpty) {
      skipped.add(SkippedRow(number, 'No name'));
      continue;
    }
    if (email.isNotEmpty && !_emailShape.hasMatch(email)) {
      skipped.add(SkippedRow(number, 'Email "$email" does not look right'));
      continue;
    }

    final phoneKeyed = phoneKey(phone);
    final emailKeyed = email.toLowerCase();
    if ((phoneKeyed.length >= 7 && seenPhones.contains(phoneKeyed)) ||
        (emailKeyed.isNotEmpty && seenEmails.contains(emailKeyed))) {
      skipped.add(SkippedRow(number, 'Repeated in this file'));
      continue;
    }
    final clashes = findDuplicates(
      phone: phone,
      email: email,
      leads: target == ImportTarget.leads ? existingLeads : const [],
      customers: existingCustomers,
    );
    if (clashes.isNotEmpty) {
      skipped.add(SkippedRow(number, 'Already saved (${clashes.first.reason})'));
      continue;
    }
    if (phoneKeyed.length >= 7) seenPhones.add(phoneKeyed);
    if (emailKeyed.isNotEmpty) seenEmails.add(emailKeyed);

    if (target == ImportTarget.customers) {
      customers.add(
        Customer(
          id: newId(),
          name: name,
          company: name == company ? '' : company,
          phone: phone,
          email: email,
          address: cell(row, ImportField.address),
          notes: cell(row, ImportField.notes),
          taxId: taxId,
          stateCode: stateFromGstin(taxId),
          createdAt: now,
        ),
      );
    } else {
      leads.add(
        Lead(
          id: newId(),
          name: name,
          company: name == company ? '' : company,
          phone: phone,
          email: email,
          source: _source(cell(row, ImportField.source)),
          value: _amount(cell(row, ImportField.value)),
          notes: cell(row, ImportField.notes),
          ownerId: ownerId,
          createdAt: now,
        ),
      );
    }
  }
  return ImportPlan(customers, leads, skipped);
}
