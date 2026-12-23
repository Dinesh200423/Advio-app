import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/logo.dart';
import 'document_pdf.dart';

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
    final share = ref.read(pdfSharerProvider);
    setState(() => _busy = true);
    try {
      // The logo is a nice-to-have: if it cannot be loaded the PDF is still made without it.
      final logo = await ref.read(logoProvider.future).catchError((_) => null);
      final data = widget.data().withLogo(logo);
      await share(await buildDocumentPdf(data), data.fileName);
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
