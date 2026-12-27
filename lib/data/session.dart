import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities.dart';
import '../domain/enums.dart';
import 'backend/backend.dart';
import 'backend/codecs.dart';
import 'logo.dart';
import 'sync_errors.dart';

/// Where the person is on the way into the app. [loading] is the moment after launch while the
/// saved login is checked.
/// [newPassword] is after a reset link opened the app, until a new password is chosen.
enum Stage { loading, signedOut, verifying, onboarding, ready, newPassword }

class Session {
  const Session({
    this.stage = Stage.signedOut,
    this.name = '',
    this.email = '',
    this.demo = false,
    this.businessId,
    this.memberId,
    this.role = Role.owner,
  });

  final Stage stage;
  final String name;
  final String email;

  /// Sample data is only loaded for the demo workspace; a new account starts empty.
  final bool demo;

  /// Set once a real account is inside its business.
  final String? businessId;
  final String? memberId;
  final Role role;

  Session copyWith({Stage? stage, String? name, String? email, bool? demo}) => Session(
    stage: stage ?? this.stage,
    name: name ?? this.name,
    email: email ?? this.email,
    demo: demo ?? this.demo,
    businessId: businessId,
    memberId: memberId,
    role: role,
  );
}

/// The current time. Refreshed every minute and whenever the app comes back to the front, so
/// "today", due dates and the trial lock never go stale while the app stays open.
class Clock extends Notifier<DateTime> {
  @override
  DateTime build() => DateTime.now();
  void refresh() => state = DateTime.now();
}

final nowProvider = NotifierProvider<Clock, DateTime>(Clock.new);

class SessionNotifier extends Notifier<Session> {
  Backend? get _backend => ref.read(backendProvider);

  /// Kept in memory only between "Create account" and "I have confirmed my email", so the
  /// person does not have to type the password twice. Never stored.
  ({String email, String password})? _pending;
  Future<void>? _resolving;

  @override
  Session build() {
    final backend = ref.watch(backendProvider);
    if (backend == null) return const Session();
    final sub = backend.authChanges.listen(_onAuthChange);
    final recovery = backend.passwordRecovery.listen((_) {
      state = Session(stage: Stage.newPassword, email: backend.currentUser?.email ?? '');
    });
    ref.onDispose(() {
      sub.cancel();
      recovery.cancel();
    });
    final user = backend.currentUser;
    if (user == null) return const Session();
    Future.microtask(
      () => _resolve(user).catchError((Object e) {
        // Offline at launch: back to sign-in with the reason, rather than a stuck splash.
        state = const Session();
        ref.read(syncErrorsProvider.notifier).report(e);
      }),
    );
    return Session(stage: Stage.loading, email: user.email, name: user.name ?? '');
  }

  void _onAuthChange(AuthUser? user) {
    if (state.demo || state.stage == Stage.newPassword) return;
    if (user == null) {
      if (state.stage != Stage.verifying) state = const Session();
      return;
    }
    // A confirmation or invitation link opened the app: carry on from where they were.
    if (state.stage == Stage.signedOut || state.stage == Stage.verifying) _resolve(user);
  }

  /// Works out where a signed-in person belongs: confirming their email, setting up a business,
  /// or straight into the business they are a member of.
  Future<void> _resolve(AuthUser user) {
    final running = _resolving;
    if (running != null) return running;
    final future = _lookUp(user);
    _resolving = future;
    unawaited(
      future.catchError((_) {}).whenComplete(() {
        if (identical(_resolving, future)) _resolving = null;
      }),
    );
    return future;
  }

  Future<void> _lookUp(AuthUser user) async {
    if (!user.confirmed) {
      state = Session(stage: Stage.verifying, email: user.email, name: user.name ?? '');
      return;
    }
    final rows = await _backend!.select('members', match: {'user_id': user.id, 'active': true});
    if (rows.isEmpty) {
      state = Session(stage: Stage.onboarding, email: user.email, name: user.name ?? '');
      return;
    }
    final me = memberCodec.fromRow(rows.first);
    state = Session(
      stage: Stage.ready,
      name: me.name,
      email: me.email,
      businessId: rows.first['business_id'] as String,
      memberId: me.id,
      role: me.role,
    );
  }

  /// Without a backend (local builds, tests) any well-formed email gets into the sample workspace.
  Future<void> signIn(String email, [String password = '']) async {
    final backend = _backend;
    if (backend == null) {
      state = Session(stage: Stage.ready, name: 'Dinesh Kumar', email: email, demo: true);
      return;
    }
    final user = await backend.signIn(email: email, password: password);
    if (user != null) await _resolve(user);
  }

  void useDemo() => state = const Session(
    stage: Stage.ready,
    name: 'Dinesh Kumar',
    email: 'demo@advio.app',
    demo: true,
  );

  Future<void> register({required String name, required String email, String password = ''}) async {
    final backend = _backend;
    if (backend == null) {
      state = Session(stage: Stage.verifying, name: name, email: email);
      return;
    }
    final user = await backend.signUp(name: name, email: email, password: password);
    if (user != null) {
      await _resolve(user);
    } else {
      _pending = (email: email, password: password);
      state = Session(stage: Stage.verifying, name: name, email: email);
    }
  }

  /// "I have confirmed my email": signs in with what they registered with. If the link has not
  /// been opened yet, the server says so and the person stays here.
  Future<void> confirmEmail() async {
    final backend = _backend;
    if (backend == null) {
      state = state.copyWith(stage: Stage.onboarding);
      return;
    }
    final pending = _pending;
    if (pending == null) {
      throw const BackendFailure('Sign in with your email and password to continue.');
    }
    await signIn(pending.email, pending.password);
    _pending = null;
  }

  /// Saves the new password after a reset link, then carries on into the app.
  Future<void> setNewPassword(String password) async {
    final backend = _backend;
    if (backend == null) return;
    await backend.updatePassword(password);
    final user = backend.currentUser;
    state = const Session();
    if (user != null) await _resolve(user);
  }

  Future<void> resendConfirmation() async => _backend?.resendConfirmation(state.email);

  Future<void> sendPasswordReset(String email) async => _backend?.sendPasswordReset(email);

  /// Creates the business (the person becomes its owner, with a 7-day trial) and goes in.
  /// Without a backend the caller has already saved [business] locally.
  Future<void> finishOnboarding(Business business, {PickedImage? logo}) async {
    final backend = _backend;
    if (backend == null) {
      state = state.copyWith(stage: Stage.ready);
      if (logo != null) await ref.read(logoProvider.notifier).set(logo);
      return;
    }
    final id = await backend.rpc('create_business', {
      'business_name': business.name,
      'business_type': business.type,
      'owner_name': state.name,
      'currency': business.currency,
    }) as String;
    // The logo is optional: if it cannot be saved now, the business is still created and the
    // owner can add it again in Settings.
    String? logoPath;
    if (logo != null) {
      try {
        logoPath = await uploadLogo(backend, id, logo);
      } on BackendFailure {
        logoPath = null;
      }
    }
    await backend.update('businesses', id, {
      'timezone': business.timezone,
      'phone': business.phone,
      'address': business.address,
      'tax_label': business.taxLabel,
      'tax_rate': business.taxRate,
      'tax_id': business.taxId,
      'logo_path': ?logoPath,
    });
    final user = backend.currentUser;
    if (user != null) await _resolve(user);
  }

  Future<void> signOut() async {
    _pending = null;
    final wasDemo = state.demo;
    state = const Session();
    if (!wasDemo) {
      try {
        await _backend?.signOut();
      } on BackendFailure {
        // Signed out locally either way.
      }
    }
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, Session>(SessionNotifier.new);

/// True when records come from the server: a real account inside its business.
final remoteProvider = Provider<Backend?>((ref) {
  final s = ref.watch(sessionProvider.select((s) => (s.demo, s.stage, s.businessId)));
  if (s.$1 || s.$2 != Stage.ready || s.$3 == null) return null;
  return ref.watch(backendProvider);
});

class BusinessNotifier extends Notifier<Business> {
  StreamSubscription<void>? _changes;

  /// Finishes when the first load from the server does. False if it could not be loaded.
  Future<bool> firstLoad = Future.value(true);

  @override
  Business build() {
    final remote = ref.watch(remoteProvider);
    if (remote != null) {
      _changes = remote.changes('businesses').listen((_) => reload());
      ref.onDispose(() => _changes?.cancel());
      firstLoad = Future.microtask(reload);
      return const Business(name: '', type: '');
    }
    return ref.watch(sessionProvider.select((s) => s.demo))
        ? const Business(
            name: 'Orbit Studio',
            type: 'Web development agency',
            email: 'hello@orbitstudio.in',
            phone: '+91 98400 12345',
            address: 'Nungambakkam, Chennai',
            taxRate: 18,
            taxId: '33ABCDE1234F1Z5',
            stateCode: '33',
            terms: '50% advance to start work. Balance on delivery. Payment due within 15 days of invoice.',
          )
        : const Business(name: '', type: '');
  }

  Future<bool> reload() async {
    final remote = ref.read(remoteProvider);
    if (remote == null) return true;
    try {
      final rows = await remote.select('businesses');
      if (rows.isNotEmpty) state = businessFromRow(rows.first);
      return rows.isNotEmpty;
    } on BackendFailure catch (e) {
      ref.read(syncErrorsProvider.notifier).report(e);
      return false;
    }
  }

  void save(Business business) {
    final before = state;
    state = business;
    final remote = ref.read(remoteProvider);
    final id = ref.read(sessionProvider).businessId;
    if (remote == null || id == null) return;
    remote
        .update('businesses', id, businessPatch(business))
        .then(
          (row) => state = businessFromRow(row),
          onError: (Object e) {
            state = before;
            ref.read(syncErrorsProvider.notifier).report(e);
          },
        );
  }
}

final businessProvider = NotifierProvider<BusinessNotifier, Business>(BusinessNotifier.new);

/// The trial starts when the workspace is created, so a new account gets seven days from the moment onboarding finishes.
/// Placeholder price until pricing is decided. Every screen reads it from here.
const monthlyPrice = 499.0;

class SubscriptionNotifier extends Notifier<Subscription> {
  StreamSubscription<void>? _changes;

  /// Finishes when the first load from the server does. False if it could not be loaded.
  Future<bool> firstLoad = Future.value(true);

  @override
  Subscription build() {
    final remote = ref.watch(remoteProvider);
    final now = ref.read(nowProvider);
    if (remote != null) {
      // The payment provider's webhook changes this row; listening means the app unlocks the
      // moment a payment goes through.
      _changes = remote.changes('subscriptions').listen((_) => reload());
      ref.onDispose(() => _changes?.cancel());
      firstLoad = Future.microtask(reload);
    }
    return Subscription(
      state: SubscriptionState.trialing,
      trialEndsAt: now.add(const Duration(days: 7)),
    );
  }

  Future<bool> reload() async {
    final remote = ref.read(remoteProvider);
    if (remote == null) return true;
    try {
      final rows = await remote.select('subscriptions');
      if (rows.isNotEmpty) state = subscriptionFromRow(rows.first);
      return true;
    } on BackendFailure catch (e) {
      ref.read(syncErrorsProvider.notifier).report(e);
      return false;
    }
  }

  /// Whether the plan can be changed from inside the app yet. Real payments arrive with the
  /// payment provider; until then only the sample workspace can try it.
  bool get canPayInApp => ref.read(remoteProvider) == null;

  /// Placeholder for a real payment: starts the monthly plan from today.
  void subscribe() {
    if (!canPayInApp) return;
    state = state.copyWith(
      state: SubscriptionState.active,
      renewsAt: ref.read(nowProvider).add(const Duration(days: 30)),
    );
  }

  /// Stops renewal. The plan keeps working until the date it was paid up to.
  void cancel() {
    if (!canPayInApp) return;
    state = state.copyWith(state: SubscriptionState.cancelled);
  }

  /// Sample workspace only: jump the trial to a given number of days left, or to ended with 0 or less.
  void previewTrial(int daysLeft) {
    if (!canPayInApp) return;
    state = Subscription(
      state: SubscriptionState.trialing,
      trialEndsAt: ref
          .read(nowProvider)
          .add(Duration(days: daysLeft, hours: daysLeft > 0 ? 0 : -1)),
    );
  }
}

final subscriptionProvider = NotifierProvider<SubscriptionNotifier, Subscription>(
  SubscriptionNotifier.new,
);

/// True when the trial or plan has run out and the workspace is closed.
final lockedProvider = Provider<bool>(
  (ref) => ref.watch(subscriptionProvider).isLocked(ref.watch(nowProvider)),
);
