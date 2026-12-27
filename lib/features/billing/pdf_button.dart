import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'document_pdf.dart';
import 'send_document.dart';

/// Builds the PDF when pressed, so nothing is generated for documents nobody downloads.
class DownloadPdfButton extends ConsumerStatefulWidget {
  const DownloadPdfButton({super.key, required this.data});
  final DocumentData Function() data;

  @override
  ConsumerState<DownloadPdfButton> createState() => _DownloadPdfButtonState();
}

class _DownloadPdfButtonState extends ConsumerState<DownloadPdfButton> {
  bool _busy = false;

  Future<void> _download() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await sharePdf(ref, widget.data());
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not create the PDF. Try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: _busy ? null : _download,
      child: Text(_busy ? 'Preparing PDF…' : 'Download PDF'),
    ),
  );
}
