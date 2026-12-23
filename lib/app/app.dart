import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/collections.dart';
import '../data/session.dart';
import '../data/sync_errors.dart';
import 'router.dart';
import 'theme.dart';

class AdvioApp extends ConsumerStatefulWidget {
  const AdvioApp({super.key});

  @override
  ConsumerState<AdvioApp> createState() => _AdvioAppState();
}

class _AdvioAppState extends ConsumerState<AdvioApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final AppLifecycleListener _lifecycle;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Keep "now" current while the app is open, so dates and the trial lock never go stale.
    _tick = Timer.periodic(
      const Duration(minutes: 1),
      (_) => ref.read(nowProvider.notifier).refresh(),
    );
    // Coming back to the app: catch up on the time and on anything changed meanwhile.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(nowProvider.notifier).refresh();
        ref.read(refreshAllProvider)();
      },
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A change the server refused has already been undone on screen; say why.
    ref.listen(syncErrorsProvider, (_, error) {
      if (error == null) return;
      _messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    });
    return MaterialApp.router(
      title: 'ADVIO',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scaffoldMessengerKey: _messenger,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
