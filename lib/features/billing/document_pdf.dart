import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../domain/entities.dart';
import '../../ui/format.dart';

/// Everything a printed quotation or invoice shows, gathered so the PDF code has no app state in it.
class DocumentData {
  const DocumentData({
    required this.title,
    required this.number,
    required this.business,
    required this.customer,
    required this.dates,
    required this.items,
    required this.totals,
    this.terms = '',
    this.paid,
  });

  final String title;
  final String number;
  final Business business;
  final Customer customer;

  /// Label and value pairs under the number, such as "Date" and "Valid until".
  final List<(String, String)> dates;
  final List<LineItem> items;
  final Totals totals;
  final String terms;

  /// Set for invoices: how much has been paid so far, so the balance can be shown.
  final double? paid;

  String get fileName => '$number.pdf';
}

Future<pw.Font> _font(String file) async =>
    pw.Font.ttf(await rootBundle.load('google_fonts/$file'));

Future<Uint8List> buildDocumentPdf(DocumentData d) async {
  final regular = await _font('Inter-Regular.ttf');
  final bold = await _font('Inter-Bold.ttf');
  final b = d.business;
  final cur = b.currency;
  const ink = PdfColor.fromInt(0xFF16181A);
  const grey = PdfColor.fromInt(0xFF5C6166);
  const line = PdfColor.fromInt(0xFFD9DAD4);

  pw.Widget cell(String text, {pw.TextAlign align = pw.TextAlign.left, bool strong = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 10,
            color: ink,
            fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );

  pw.Widget totalLine(String label, String value, {bool strong = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: strong ? 12 : 10, color: strong ? ink : grey),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: strong ? 12 : 10,
            fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    ),
  );

  final doc = pw.Document(title: '${d.title} ${d.number}', author: b.name);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      build: (_) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(b.name, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                if (b.address.isNotEmpty)
                  pw.Text(b.address, style: const pw.TextStyle(fontSize: 9, color: grey)),
                if (b.email.isNotEmpty)
                  pw.Text(b.email, style: const pw.TextStyle(fontSize: 9, color: grey)),
                if (b.phone.isNotEmpty)
                  pw.Text(b.phone, style: const pw.TextStyle(fontSize: 9, color: grey)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(d.title, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                pw.Text(d.number, style: const pw.TextStyle(fontSize: 11, color: grey)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 28),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Bill to', style: const pw.TextStyle(fontSize: 9, color: grey)),
                pw.SizedBox(height: 3),
                pw.Text(
                  d.customer.displayName,
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                ),
                if (d.customer.company.isNotEmpty)
                  pw.Text(d.customer.name, style: const pw.TextStyle(fontSize: 10)),
                if (d.customer.address.isNotEmpty)
                  pw.Text(d.customer.address, style: const pw.TextStyle(fontSize: 10, color: grey)),
                if (d.customer.email.isNotEmpty)
                  pw.Text(d.customer.email, style: const pw.TextStyle(fontSize: 10, color: grey)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                for (final (label, value) in d.dates)
                  pw.Row(
                    children: [
                      pw.Text('$label  ', style: const pw.TextStyle(fontSize: 10, color: grey)),
                      pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 24),
        pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(5),
            1: pw.FlexColumnWidth(1),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(2),
          },
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: line, width: 0.5),
            bottom: pw.BorderSide(color: line, width: 0.5),
          ),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: ink, width: 1)),
              ),
              children: [
                cell('Description', strong: true),
                cell('Qty', align: pw.TextAlign.right, strong: true),
                cell('Rate', align: pw.TextAlign.right, strong: true),
                cell('Amount', align: pw.TextAlign.right, strong: true),
              ],
            ),
            for (final i in d.items)
              pw.TableRow(
                children: [
                  cell(i.description),
                  cell(
                    i.quantity == i.quantity.roundToDouble()
                        ? i.quantity.toStringAsFixed(0)
                        : '${i.quantity}',
                    align: pw.TextAlign.right,
                  ),
                  cell(money(i.rate, cur), align: pw.TextAlign.right),
                  cell(money(i.amount, cur), align: pw.TextAlign.right),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.SizedBox(
            width: 230,
            child: pw.Column(
              children: [
                totalLine('Subtotal', money(d.totals.subtotal, cur)),
                if (d.totals.discount > 0)
                  totalLine('Discount', '-${money(d.totals.discount, cur)}'),
                if (d.totals.taxRate > 0)
                  totalLine(
                    '${b.taxLabel} (${d.totals.taxRate.toStringAsFixed(d.totals.taxRate == d.totals.taxRate.roundToDouble() ? 0 : 2)}%)',
                    money(d.totals.tax, cur),
                  ),
                pw.Divider(color: ink, thickness: 1),
                totalLine('Total', money(d.totals.total, cur), strong: true),
                if (d.paid != null && d.paid! > 0) ...[
                  totalLine('Paid', '-${money(d.paid!, cur)}'),
                  totalLine(
                    'Balance due',
                    money((d.totals.total - d.paid!).clamp(0, double.infinity), cur),
                    strong: true,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (d.terms.isNotEmpty) ...[
          pw.SizedBox(height: 28),
          pw.Text('Terms', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 3),
          pw.Text(d.terms, style: const pw.TextStyle(fontSize: 9, color: grey, lineSpacing: 2)),
        ],
      ],
    ),
  );
  return doc.save();
}

/// Hands a finished PDF to the device's share or save sheet. Replaced in tests.
typedef PdfSharer = Future<void> Function(Uint8List bytes, String fileName);

final pdfSharerProvider = Provider<PdfSharer>(
  (_) =>
      (bytes, fileName) => Printing.sharePdf(bytes: bytes, filename: fileName),
);
