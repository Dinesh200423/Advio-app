import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';
import 'package:freelance_os/features/billing/document_pdf.dart';
import 'package:freelance_os/features/billing/send_document.dart';
import 'package:freelance_os/ui/contact.dart';

import 'helpers.dart';

void main() {
  test('message links keep spaces, lines and symbols intact', () {
    const text = 'Hello Divya,\n₹1,000 & 5% + tax';
    final whatsapp = whatsappMessageLink('98765 43210', text);
    expect(whatsapp.toString(), startsWith('https://wa.me/919876543210?text=Hello%20Divya'));
    expect(whatsapp.queryParameters['text'], text);
    expect(whatsappMessageLink('', text).toString(), startsWith('https://wa.me/?text='));

    final email = emailMessageLink('a@b.in', 'Invoice 1', text);
    expect(email.toString(), startsWith('mailto:a@b.in?subject=Invoice%201&body=Hello%20Divya'));
    expect(email.toString(), isNot(contains('+')));
    expect(email.queryParameters['body'], text.replaceAll('\n', '\r\n'));
  });

  group('invoice message', () {
    final now = DateTime(2026, 12, 27);
    final customer = Customer(id: 'c', name: 'Divya', createdAt: now);
    const business = Business(name: 'Orbit', type: 'x', paymentDetails: 'UPI: orbit@upi');
    final invoice = Invoice(
      id: 'i',
      number: 'INV-0001',
      customerId: 'c',
      issueDate: now,
      dueDate: DateTime(2026, 12, 30),
      items: const [LineItem(description: 'Site', rate: 1000)],
    );
    String body(InvoiceStatus status, double balance) => invoiceMessage(
      invoice,
      status: status,
      balance: balance,
      customer: customer,
      business: business,
      now: now,
    ).body;

    test('asks for payment, reminds, or says thank you', () {
      expect(body(InvoiceStatus.issued, 1000), contains('for ₹1,000. Please pay by 30 Dec.'));
      expect(body(InvoiceStatus.issued, 1000), contains('UPI: orbit@upi'));
      expect(body(InvoiceStatus.partiallyPaid, 400), contains('₹400 is left to pay by 30 Dec.'));
      expect(body(InvoiceStatus.overdue, 400), contains('reminder that ₹400'));
      expect(body(InvoiceStatus.paid, 0), contains('received full payment of ₹1,000'));
      expect(body(InvoiceStatus.paid, 0), isNot(contains('UPI')));
    });
  });

  Future<(ProviderContainer, List<Uri>)> open(
    WidgetTester tester,
    String path, {
    bool works = true,
  }) async {
    final opened = <Uri>[];
    final container = await pumpDemo(
      tester,
      path,
      overrides: [
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return works;
        }),
      ],
    );
    return (container, opened);
  }

  Future<void> makeDraft(WidgetTester tester, ProviderContainer container) async {
    container.read(quotationsProvider.notifier).setStatus('q1', QuotationStatus.draft);
    await tester.pumpAndSettle();
  }

  QuotationStatus status(ProviderContainer c) =>
      c.read(quotationsProvider).firstWhere((q) => q.id == 'q1').status;

  testWidgets('sending a draft opens WhatsApp, then asks before locking it', (tester) async {
    final (container, opened) = await open(tester, '/billing/quotations/q1');
    await makeDraft(tester, container);

    await tapVisible(tester, find.text('Send to customer'));
    await tester.tap(find.text('WhatsApp message'));
    await tester.pumpAndSettle();
    expect(opened.single.host, 'wa.me');
    expect(opened.single.queryParameters['text'], contains('quotation QT-0003 from Orbit Studio'));
    expect(status(container), QuotationStatus.draft, reason: 'opening WhatsApp is not sending');

    await tester.tap(find.text('Not yet'));
    await tester.pumpAndSettle();
    expect(status(container), QuotationStatus.draft);

    await tapVisible(tester, find.text('Send to customer'));
    await tester.tap(find.text('Email message'));
    await tester.pumpAndSettle();
    expect(opened.last.scheme, 'mailto');
    await tester.tap(find.text('Yes, mark as sent'));
    await tester.pumpAndSettle();
    expect(status(container), QuotationStatus.sent);
    expect(find.text('Send again'), findsOneWidget);
  });

  testWidgets('when the app cannot be opened it says so and asks nothing', (tester) async {
    final (container, _) = await open(tester, '/billing/quotations/q1', works: false);
    await makeDraft(tester, container);
    await tapVisible(tester, find.text('Send to customer'));
    await tester.tap(find.text('WhatsApp message'));
    await tester.pumpAndSettle();
    expect(find.text('Could not open WhatsApp on this device.'), findsOneWidget);
    expect(find.text('Yes, mark as sent'), findsNothing);
    expect(status(container), QuotationStatus.draft);
  });

  testWidgets('an overdue invoice sends a reminder; a draft invoice cannot be sent', (
    tester,
  ) async {
    final (_, opened) = await open(tester, '/billing/invoices/i1');
    await tapVisible(tester, find.text('Send a reminder'));
    await tester.tap(find.text('WhatsApp message'));
    await tester.pumpAndSettle();
    expect(opened.single.queryParameters['text'], contains('This is a reminder that'));

    await open(tester, '/billing/invoices/i4');
    expect(find.text('Issue invoice'), findsOneWidget);
    expect(find.text('Send to customer'), findsNothing);
  });

  testWidgets('sharing the PDF passes the file, the message and the address', (tester) async {
    Uint8List? file;
    String? text;
    List<String>? to;
    await pumpDemo(
      tester,
      '/billing/invoices/i1',
      overrides: [
        pdfSharerProvider.overrideWithValue((bytes, name, {subject, body, emails}) async {
          file = bytes;
          text = body;
          to = emails;
          return true;
        }),
      ],
    );
    await tapVisible(tester, find.text('Send a reminder'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Share the PDF'));
      for (var i = 0; i < 50 && file == null; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(String.fromCharCodes(file!.take(5)), '%PDF-');
    expect(text, contains('INV-0004'));
    expect(to!.single, contains('@'));
  });
}
