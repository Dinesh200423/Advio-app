import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/tokens.dart';
import '../../data/logo.dart';
import '../../domain/entities.dart';
import '../../domain/enums.dart';
import '../../ui/contact.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'document_pdf.dart';

/// What the customer reads, whichever way it is sent.
class DocumentMessage {
  const DocumentMessage({required this.subject, required this.body});
  final String subject;
  final String body;
}

DocumentMessage quotationMessage(
  Quotation q,
  Customer customer,
  Business business,
  DateTime now,
) => DocumentMessage(
  subject: 'Quotation ${q.number} from ${business.name}',
  body: [
    'Hello ${customer.name},',
    'Here is quotation ${q.number} from ${business.name} for '
        '${money(q.totals.total, business.currency)}. It is valid until ${shortDate(q.validUntil, now)}.',
    'Reply to accept it, or if you have any questions.',
    'Thank you,\n${business.name}',
  ].join('\n\n'),
);

/// A new bill, a reminder or a thank you, depending on where the invoice stands.
DocumentMessage invoiceMessage(
  Invoice invoice, {
  required InvoiceStatus status,
  required double balance,
  required Customer customer,
  required Business business,
  required DateTime now,
}) {
  final number = invoice.number;
  final total = money(invoice.totals.total, business.currency);
  final left = money(balance, business.currency);
  final due = shortDate(invoice.dueDate, now);
  final paid = status == InvoiceStatus.paid;
  final overdue = status == InvoiceStatus.overdue;
  return DocumentMessage(
    subject: overdue
        ? 'Reminder: invoice $number from ${business.name}'
        : 'Invoice $number from ${business.name}',
    body: [
      'Hello ${customer.name},',
      if (paid)
        'We have received full payment of $total for invoice $number.'
      else if (overdue)
        'This is a reminder that $left on invoice $number was due on $due.'
      else if (balance < invoice.totals.total)
        'Here is invoice $number from ${business.name} for $total. $left is left to pay by $due.'
      else
        'Here is invoice $number from ${business.name} for $total. Please pay by $due.',
      if (!paid && business.paymentDetails.trim().isNotEmpty)
        'How to pay:\n${business.paymentDetails.trim()}',
      'Thank you,\n${business.name}',
    ].join('\n\n'),
  );
}

enum _Way { pdf, whatsapp, email }

/// Lets the person choose how to send a quotation or invoice, with the message already written.
/// The app cannot see whether they pressed send in the other app, so [onOpened] is where the
/// caller may ask.
class SendButton extends ConsumerStatefulWidget {
  const SendButton({
    super.key,
    required this.label,
    required this.data,
    required this.message,
    this.primary = false,
    this.onOpened,
  });
  final String label;
  final DocumentData Function() data;
  final DocumentMessage Function() message;
  final bool primary;
  final Future<void> Function()? onOpened;

  @override
  ConsumerState<SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends ConsumerState<SendButton> {
  bool _busy = false;

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final data = widget.data();
    final message = widget.message();
    final customer = data.customer;
    final way = await showModalBottomSheet<_Way>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SendSheet(number: data.number, customer: customer),
    );
    if (way == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final opened = switch (way) {
        _Way.pdf => await sharePdf(
          ref,
          data,
          subject: message.subject,
          body: message.body,
          emails: [if (customer.email.trim().isNotEmpty) customer.email.trim()],
        ),
        _Way.whatsapp => await ref.read(linkOpenerProvider)(
          whatsappMessageLink(customer.phone, message.body),
        ),
        _Way.email => await ref.read(linkOpenerProvider)(
          emailMessageLink(customer.email, message.subject, message.body),
        ),
      };
      if (!opened) {
        // Closing the share sheet without choosing anything is not a problem to report.
        if (way != _Way.pdf) {
          final app = way == _Way.whatsapp ? 'WhatsApp' : 'your email app';
          messenger.showSnackBar(SnackBar(content: Text('Could not open $app on this device.')));
        }
        return;
      }
      if (mounted) await widget.onOpened?.call();
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            way == _Way.pdf
                ? 'Could not create the PDF. Try again.'
                : 'Could not open the message. Try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy ? null : _send;
    final label = Text(_busy ? 'Opening…' : widget.label);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: SizedBox(
        width: double.infinity,
        child: widget.primary
            ? FilledButton(onPressed: onPressed, child: label)
            : OutlinedButton(onPressed: onPressed, child: label),
      ),
    );
  }
}

/// Makes the PDF, with the logo if it can be loaded, and hands it to the device to share or save.
/// False if the person closed the share sheet.
Future<bool> sharePdf(
  WidgetRef ref,
  DocumentData document, {
  String? subject,
  String? body,
  List<String>? emails,
}) async {
  final share = ref.read(pdfSharerProvider);
  final logo = await ref.read(logoProvider.future).catchError((_) => null);
  final data = document.withLogo(logo);
  return share(
    await buildDocumentPdf(data),
    data.fileName,
    subject: subject,
    body: body,
    emails: emails,
  );
}

class _SendSheet extends StatelessWidget {
  const _SendSheet({required this.number, required this.customer});
  final String number;
  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final phone = customer.phone.trim();
    final email = customer.email.trim();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Send $number', style: Type.heading),
            const SizedBox(height: Gap.md),
            RuledRow(
              title: kIsWeb ? 'Download the PDF' : 'Share the PDF',
              subtitle: kIsWeb
                  ? 'Saves the file so you can attach it yourself.'
                  : 'Pick WhatsApp, Gmail or another app. The file is attached.',
              onTap: () => Navigator.pop(context, _Way.pdf),
            ),
            RuledRow(
              title: 'WhatsApp message',
              subtitle: phone.isEmpty
                  ? 'No phone number saved. You choose the chat. Text only.'
                  : 'To $phone. Text only, without the PDF.',
              onTap: () => Navigator.pop(context, _Way.whatsapp),
            ),
            RuledRow(
              title: 'Email message',
              subtitle: email.isEmpty
                  ? 'No email saved. You add the address. Text only.'
                  : 'To $email. Text only, without the PDF.',
              onTap: () => Navigator.pop(context, _Way.email),
            ),
          ],
        ),
      ),
    );
  }
}
