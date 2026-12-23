import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'data/backend/backend.dart';
import 'data/backend/supabase_backend.dart';

/// Run with `flutter run --dart-define-from-file=env.json` to use the Supabase project in
/// env.json. Without it the app runs on its own, with the sample workspace only.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final backend = BackendConfig.isConfigured ? await SupabaseBackend.initialize() : null;
  runApp(
    ProviderScope(
      overrides: [if (backend != null) backendProvider.overrideWithValue(backend)],
      child: const AdvioApp(),
    ),
  );
}
