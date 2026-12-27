import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a link outside the app. Replaced in tests so nothing really launches.
typedef LinkOpener = Future<bool> Function(Uri uri);

final linkOpenerProvider = Provider<LinkOpener>(
  (_) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// The last ten digits of a phone number, which is how two spellings of one number are compared.
String phoneKey(String s) {
  final d = _digits(s);
  return d.length > 10 ? d.substring(d.length - 10) : d;
}

Uri? callLink(String phone) =>
    _digits(phone).isEmpty ? null : Uri(scheme: 'tel', path: phone.trim().replaceAll(' ', ''));

/// WhatsApp wants the country code. A bare ten-digit number is taken to be Indian.
Uri? whatsappLink(String phone, {String defaultCode = '91'}) {
  var d = _digits(phone);
  if (d.isEmpty) return null;
  if (d.length == 10) d = '$defaultCode$d';
  return Uri.https('wa.me', '/$d');
}

Uri? emailLink(String email) =>
    email.trim().isEmpty ? null : Uri(scheme: 'mailto', path: email.trim());

// Spaces must be sent as %20: some mail apps show the "+" that a normal query string uses.
String _query(Map<String, String> fields) =>
    fields.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');

/// WhatsApp with [text] ready to send. Without a phone number, WhatsApp asks which chat.
Uri whatsappMessageLink(String phone, String text) =>
    (whatsappLink(phone) ?? Uri.https('wa.me', '/')).replace(query: _query({'text': text}));

/// A new email with everything filled in. Without an address, the person adds it.
Uri emailMessageLink(String email, String subject, String body) => Uri(
  scheme: 'mailto',
  path: email.trim(),
  query: _query({'subject': subject, 'body': body.replaceAll('\n', '\r\n')}),
);
