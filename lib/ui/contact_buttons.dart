import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/tokens.dart';
import 'contact.dart';

/// Call, WhatsApp and Email for a person. A button is disabled when there is nothing to use it with.
class ContactButtons extends ConsumerWidget {
  const ContactButtons({super.key, required this.phone, required this.email});
  final String phone;
  final String email;

  Future<void> _open(BuildContext context, WidgetRef ref, Uri? uri, String what) async {
    if (uri == null) return;
    final ok = await ref.read(linkOpenerProvider)(uri);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not open $what on this device.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tight = OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12));
    Widget button(String label, IconData icon, Uri? uri, String what) => Expanded(
      child: OutlinedButton(
        style: tight,
        onPressed: uri == null ? null : () => _open(context, ref, uri, what),
        // Scales down rather than overflowing when the phone's text size is large.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Icon(icon, size: 18), const SizedBox(width: 6), Text(label)],
          ),
        ),
      ),
    );
    return Row(
      children: [
        button('Call', Icons.call_outlined, callLink(phone), 'the phone'),
        const SizedBox(width: Gap.sm),
        button('WhatsApp', Icons.chat_outlined, whatsappLink(phone), 'WhatsApp'),
        const SizedBox(width: Gap.sm),
        button('Email', Icons.mail_outline_rounded, emailLink(email), 'email'),
      ],
    );
  }
}
