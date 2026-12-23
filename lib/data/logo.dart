import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'backend/backend.dart';
import 'session.dart';

const logoBucket = 'logos';

/// The largest logo the server accepts.
const maxLogoBytes = 1024 * 1024;

/// A picture chosen from the phone.
class PickedImage {
  const PickedImage(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType;

  String get extension => switch (contentType) {
    'image/jpeg' => 'jpg',
    'image/webp' => 'webp',
    _ => 'png',
  };
}

typedef ImageChooser = Future<PickedImage?> Function();

/// Opens the gallery, shrinks the picture to something sensible for a document header, and
/// returns it. Replaced in tests.
final logoPickerProvider = Provider<ImageChooser>(
  (_) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 90,
    );
    if (file == null) return null;
    final name = file.name.toLowerCase();
    final type = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    return PickedImage(await file.readAsBytes(), type);
  },
);

/// Uploads [image] as this business's logo and returns where it was stored.
Future<String> uploadLogo(Backend backend, String businessId, PickedImage image) async {
  if (image.bytes.length > maxLogoBytes) {
    throw const BackendFailure('That picture is too big. Choose one under 1 MB.');
  }
  final path = '$businessId/logo-${DateTime.now().millisecondsSinceEpoch}.${image.extension}';
  await backend.uploadFile(logoBucket, path, image.bytes, image.contentType);
  return path;
}

/// The business logo as picture bytes, or null if there is none. Read it to draw the logo or to
/// print it on a PDF; call [set] or [remove] to change it.
class Logo extends AsyncNotifier<Uint8List?> {
  @override
  Future<Uint8List?> build() async {
    final remote = ref.watch(remoteProvider);
    final path = ref.watch(businessProvider.select((b) => b.logoPath));
    if (remote == null || path == null) return null;
    try {
      return await remote.downloadFile(logoBucket, path);
    } on BackendFailure {
      return null; // a missing logo should never block a screen or a PDF
    }
  }

  /// Shows the new logo at once, then saves it. Throws [BackendFailure] if it cannot be saved.
  Future<void> set(PickedImage image) async {
    final remote = ref.read(remoteProvider);
    final businessId = ref.read(sessionProvider).businessId;
    if (remote == null || businessId == null) {
      state = AsyncData(image.bytes);
      return;
    }
    final old = ref.read(businessProvider).logoPath;
    final path = await uploadLogo(remote, businessId, image);
    state = AsyncData(image.bytes);
    ref.read(businessProvider.notifier).save(ref.read(businessProvider).copyWith(logoPath: path));
    if (old != null) {
      try {
        await remote.removeFile(logoBucket, old);
      } on BackendFailure {
        // An orphaned file is harmless; the new logo is already in use.
      }
    }
  }

  Future<void> remove() async {
    final remote = ref.read(remoteProvider);
    final old = ref.read(businessProvider).logoPath;
    state = const AsyncData(null);
    if (remote == null) return;
    ref.read(businessProvider.notifier).save(ref.read(businessProvider).copyWith(clearLogo: true));
    if (old != null) {
      try {
        await remote.removeFile(logoBucket, old);
      } on BackendFailure {
        // Already detached from the business; nothing to show.
      }
    }
  }
}

final logoProvider = AsyncNotifierProvider<Logo, Uint8List?>(Logo.new);
