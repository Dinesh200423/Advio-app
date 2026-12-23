import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/backend/backend.dart';
import 'package:freelance_os/data/logo.dart';
import 'package:freelance_os/data/session.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/tax.dart';
import 'package:freelance_os/features/billing/document_pdf.dart';

import 'remote_sync_test.dart' show settle, signedIn;
import 'support/fake_backend.dart';

// A 1x1 transparent PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// A new login with no business yet, whose setup call creates one the way the server does.
FakeBackend newLogin() {
  final b = FakeBackend(
    user: const AuthUser(id: 'user-9', email: 'new@example.com', confirmed: true),
  );
  b.rpcResults['create_business'] = (p) {
    b.table('businesses').add({'id': 'biz-new', 'name': p['business_name']});
    b.table('members').add({
      'id': 'm-new',
      'business_id': 'biz-new',
      'user_id': 'user-9',
      'name': 'New Owner',
      'email': 'new@example.com',
      'role': 'owner',
      'active': true,
    });
    return 'biz-new';
  };
  return b;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('tax numbers', () {
    test('GST numbers are called GSTIN, other taxes get a plain name', () {
      expect(taxIdName('GST'), 'GSTIN');
      expect(taxIdName('gst'), 'GSTIN');
      expect(taxIdName('VAT'), 'VAT number');
      expect(taxIdName(''), 'Tax number');
    });

    test('a GSTIN must have the 15-character shape, but blank is fine', () {
      expect(validateTaxId('', taxLabel: 'GST'), isNull);
      expect(validateTaxId('33abcde1234f1z5', taxLabel: 'GST'), isNull);
      expect(validateTaxId('33 ABCDE 1234 F1Z5', taxLabel: 'GST'), isNull);
      expect(validateTaxId('12345', taxLabel: 'GST'), isNotNull);
      expect(validateTaxId('GB123456789', taxLabel: 'VAT'), isNull);
      expect(validateTaxId('A' * 31, taxLabel: 'VAT'), isNotNull);
    });

    test('each currency suggests its usual tax', () {
      expect(defaultTaxFor('INR'), (name: 'GST', rate: 18.0));
      expect(defaultTaxFor('GBP').name, 'VAT');
      expect(defaultTaxFor('USD').rate, 0);
    });
  });

  group('logo', () {
    test('a chosen logo is uploaded, remembered on the business, and replaced cleanly', () async {
      final b = signedInOwner();
      final c = await signedIn(b);
      c.listen(logoProvider, (_, _) {});
      await settle();
      expect(c.read(logoProvider).value, isNull);

      await c.read(logoProvider.notifier).set(PickedImage(_png, 'image/png'));
      await settle();
      final first = c.read(businessProvider).logoPath!;
      expect(first, startsWith('biz-1/logo-'));
      expect(b.files['logos/$first'], _png);
      expect(c.read(logoProvider).value, _png);

      await c.read(logoProvider.notifier).set(PickedImage(_png, 'image/jpeg'));
      await settle();
      expect(c.read(businessProvider).logoPath, isNot(first));
      expect(b.files.containsKey('logos/$first'), isFalse, reason: 'old file is cleaned up');

      await c.read(logoProvider.notifier).remove();
      await settle();
      expect(c.read(businessProvider).logoPath, isNull);
      expect(c.read(logoProvider).value, isNull);
      expect(b.files, isEmpty);
    });

    test('a logo that cannot be uploaded changes nothing and says so', () async {
      final b = signedInOwner()..refuse.add('files');
      final c = await signedIn(b);
      await expectLater(
        c.read(logoProvider.notifier).set(PickedImage(_png, 'image/png')),
        throwsA(isA<BackendFailure>()),
      );
      expect(c.read(businessProvider).logoPath, isNull);
    });

    test('a picture over 1 MB is refused before upload', () async {
      final b = signedInOwner();
      final c = await signedIn(b);
      await expectLater(
        c.read(logoProvider.notifier).set(PickedImage(Uint8List(maxLogoBytes + 1), 'image/png')),
        throwsA(isA<BackendFailure>()),
      );
      expect(b.files, isEmpty);
    });
  });

  group('onboarding saves the business details', () {
    test('address, GSTIN, tax and logo land on the new business', () async {
      final b = newLogin();
      final c = await signedIn(b);
      expect(c.read(sessionProvider).stage, Stage.onboarding);
      await c
          .read(sessionProvider.notifier)
          .finishOnboarding(
            const Business(
              name: 'Neo Studio',
              type: 'Design studio',
              address: '12 Mount Road, Chennai',
              taxLabel: 'GST',
              taxRate: 18,
              taxId: '33ABCDE1234F1Z5',
            ),
            logo: PickedImage(_png, 'image/png'),
          );
      await settle();
      final row = b.table('businesses').single;
      expect(row['address'], '12 Mount Road, Chennai');
      expect(row['tax_id'], '33ABCDE1234F1Z5');
      expect(row['tax_rate'], 18);
      expect((row['logo_path'] as String), startsWith('${row['id']}/logo-'));
      expect(b.files, hasLength(1));
    });

    test('a logo that fails to upload does not stop the business being created', () async {
      final b = newLogin()..refuse.add('files');
      final c = await signedIn(b);
      await c
          .read(sessionProvider.notifier)
          .finishOnboarding(
            const Business(name: 'Neo Studio', type: 'Design studio'),
            logo: PickedImage(_png, 'image/png'),
          );
      await settle();
      expect(c.read(sessionProvider).stage, Stage.ready);
      expect(b.table('businesses').single['logo_path'], isNull);
    });
  });

  group('printed documents', () {
    DocumentData data({Uint8List? logo, String pay = ''}) => DocumentData(
      title: 'Invoice',
      number: 'INV-0001',
      business: const Business(name: 'Neo Studio', type: 'Design studio', taxId: '33ABCDE1234F1Z5'),
      customer: Customer(
        id: 'c1',
        name: 'Ravi',
        createdAt: DateTime(2026, 1, 1),
        taxId: '29ABCDE1234F1Z5',
      ),
      dates: const [],
      items: const [LineItem(description: 'Logo design', rate: 1000)],
      totals: Totals(const [LineItem(description: 'Logo design', rate: 1000)], 0, 18),
      logo: logo,
      paymentDetails: pay,
    );

    test('the PDF builds with a logo, GSTINs and payment details', () async {
      final bytes = await buildDocumentPdf(data(logo: _png, pay: 'UPI: neo@upi'));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('a damaged logo does not stop the PDF being made', () async {
      final bytes = await buildDocumentPdf(data(logo: Uint8List.fromList([1, 2, 3])));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('withLogo keeps everything else', () {
      final d = data(pay: 'UPI: neo@upi').withLogo(_png);
      expect(d.logo, _png);
      expect(d.paymentDetails, 'UPI: neo@upi');
      expect(d.number, 'INV-0001');
    });
  });
}
