import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backend/backend.dart';

/// The latest change the server refused or could not receive. The shell shows it, and the
/// change itself has already been rolled back on screen.
class SyncError {
  const SyncError(this.message, this.serial);
  final String message;

  /// Increases with every report, so the same message twice still shows twice.
  final int serial;
}

class SyncErrors extends Notifier<SyncError?> {
  int _serial = 0;

  @override
  SyncError? build() => null;

  void report(Object error) {
    final message = error is BackendFailure
        ? error.message
        : 'Something went wrong. Try again in a moment.';
    state = SyncError(message, ++_serial);
  }
}

final syncErrorsProvider = NotifierProvider<SyncErrors, SyncError?>(SyncErrors.new);
