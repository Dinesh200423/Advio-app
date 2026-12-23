import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/tokens.dart';

/// The business logo with buttons to add, change or remove it.
/// It only shows and reports taps; the caller decides where the picture goes.
class LogoPicker extends StatelessWidget {
  const LogoPicker({
    super.key,
    required this.bytes,
    required this.onPick,
    required this.onRemove,
    this.busy = false,
  });

  final Uint8List? bytes;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final has = bytes != null;
    return Row(
      children: [
        Semantics(
          label: has ? 'Business logo' : 'No logo yet',
          image: true,
          child: Container(
            width: 76,
            height: 76,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Palette.line),
            ),
            child: has
                ? Image.memory(
                    bytes!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                  )
                : const Icon(Icons.storefront_outlined, size: 32, color: Palette.mute),
          ),
        ),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.xs,
            children: [
              OutlinedButton(
                onPressed: busy ? null : onPick,
                child: Text(busy ? 'Saving…' : (has ? 'Change logo' : 'Add logo')),
              ),
              if (has) TextButton(onPressed: busy ? null : onRemove, child: const Text('Remove')),
            ],
          ),
        ),
      ],
    );
  }
}
