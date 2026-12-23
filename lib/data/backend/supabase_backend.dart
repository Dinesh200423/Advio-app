import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'backend.dart';

/// Project URL and public (anon) key, from `--dart-define-from-file=env.json`.
/// The anon key is safe in the app: row-level security decides what each person may do.
class BackendConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Where email links (confirm, reset, invite) should open the app.
  static const redirectUrl = String.fromEnvironment(
    'AUTH_REDIRECT_URL',
    defaultValue: 'advio://auth',
  );

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}

class SupabaseBackend implements Backend {
  SupabaseBackend(this._client);

  static Future<SupabaseBackend> initialize() async {
    await sb.Supabase.initialize(url: BackendConfig.url, publishableKey: BackendConfig.anonKey);
    return SupabaseBackend(sb.Supabase.instance.client);
  }

  final sb.SupabaseClient _client;

  static AuthUser? _user(sb.User? u) => u == null
      ? null
      : AuthUser(
          id: u.id,
          email: u.email ?? '',
          confirmed: u.emailConfirmedAt != null,
          name: u.userMetadata?['name'] as String?,
        );

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on sb.AuthRetryableFetchException {
      // The request never reached the server: no signal, DNS or a blocking VPN or ad filter.
      throw const BackendFailure(
        'Could not reach the server. Check your internet connection and try again.',
      );
    } on sb.AuthException catch (e) {
      throw BackendFailure(explainAuthError(e.message, e.statusCode, e.code), code: e.code);
    } on sb.PostgrestException catch (e) {
      throw BackendFailure(explainDbError(e.message, e.code), code: e.code);
    } on sb.StorageException catch (e) {
      throw BackendFailure(
        e.statusCode == '413'
            ? 'That picture is too big. Choose one under 1 MB.'
            : 'Could not save the picture. Check your connection and try again.',
        code: e.statusCode,
      );
    } on sb.FunctionException catch (e) {
      final details = e.details;
      final message = details is Map && details['error'] is String
          ? details['error'] as String
          : 'Something went wrong. Try again in a moment.';
      throw BackendFailure(message, code: '${e.status}');
    } on BackendFailure {
      rethrow;
    } catch (_) {
      throw const BackendFailure(
        'Could not reach the server. Check your connection and try again.',
      );
    }
  }

  // Auth --------------------------------------------------------------------------------------

  @override
  AuthUser? get currentUser => _user(_client.auth.currentUser);

  @override
  Stream<AuthUser?> get authChanges =>
      _client.auth.onAuthStateChange.map((s) => _user(s.session?.user));

  @override
  Future<AuthUser?> signIn({required String email, required String password}) => _guard(() async {
    final r = await _client.auth.signInWithPassword(email: email, password: password);
    return _user(r.user);
  });

  @override
  Future<AuthUser?> signUp({
    required String name,
    required String email,
    required String password,
  }) => _guard(() async {
    final r = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'name': name},
      emailRedirectTo: BackendConfig.redirectUrl,
    );
    // An address that already has an account gets a look-alike success with no identities, so
    // the server does not reveal which emails exist. Say so instead of waiting for an email.
    if (r.user?.identities?.isEmpty ?? false) {
      throw const BackendFailure(
        'An account with this email already exists. Sign in instead, or reset your password.',
      );
    }
    return r.session == null ? null : _user(r.user);
  });

  @override
  Future<void> resendConfirmation(String email) => _guard(
    () => _client.auth.resend(
      type: sb.OtpType.signup,
      email: email,
      emailRedirectTo: BackendConfig.redirectUrl,
    ),
  );

  @override
  Future<void> sendPasswordReset(String email) => _guard(
    () => _client.auth.resetPasswordForEmail(email, redirectTo: BackendConfig.redirectUrl),
  );

  @override
  Stream<void> get passwordRecovery => _client.auth.onAuthStateChange
      .where((s) => s.event == sb.AuthChangeEvent.passwordRecovery)
      .map((_) {});

  @override
  Future<void> updatePassword(String password) =>
      _guard(() => _client.auth.updateUser(sb.UserAttributes(password: password)));

  @override
  Future<void> signOut() => _guard(() => _client.auth.signOut());

  // Data --------------------------------------------------------------------------------------

  @override
  Future<List<Map<String, dynamic>>> select(
    String table, {
    String columns = '*',
    Map<String, Object> match = const {},
    String? orderBy,
    bool ascending = false,
  }) => _guard(() async {
    final query = _client.from(table).select(columns).match(match);
    final rows = orderBy == null ? await query : await query.order(orderBy, ascending: ascending);
    return List<Map<String, dynamic>>.from(rows);
  });

  @override
  Future<Map<String, dynamic>> insert(
    String table,
    Map<String, dynamic> row, {
    String columns = '*',
  }) => _guard(() => _client.from(table).insert(row).select(columns).single());

  @override
  Future<Map<String, dynamic>> update(
    String table,
    String id,
    Map<String, dynamic> patch, {
    String columns = '*',
  }) => _guard(() async {
    final rows = await _client.from(table).update(patch).eq('id', id).select(columns);
    if (rows.isEmpty) {
      throw const BackendFailure('You do not have permission to change this.');
    }
    return rows.first;
  });

  @override
  Future<void> updateWhere(String table, Map<String, Object> match, Map<String, dynamic> patch) =>
      _guard(() => _client.from(table).update(patch).match(match));

  @override
  Future<void> delete(String table, String id) => _guard(() async {
    final rows = await _client.from(table).delete().eq('id', id).select('id');
    if (rows.isEmpty) {
      throw const BackendFailure('You do not have permission to delete this.');
    }
  });

  @override
  Future<dynamic> rpc(String function, [Map<String, dynamic> params = const {}]) =>
      _guard(() => _client.rpc(function, params: params));

  @override
  Future<void> uploadFile(String bucket, String path, Uint8List bytes, String contentType) =>
      _guard(
        () => _client.storage
            .from(bucket)
            .uploadBinary(path, bytes, fileOptions: sb.FileOptions(contentType: contentType)),
      );

  @override
  Future<Uint8List> downloadFile(String bucket, String path) =>
      _guard(() => _client.storage.from(bucket).download(path));

  @override
  Future<void> removeFile(String bucket, String path) =>
      _guard(() => _client.storage.from(bucket).remove([path]));

  @override
  Future<Map<String, dynamic>> invoke(String function, Map<String, dynamic> body) =>
      _guard(() async {
        final r = await _client.functions.invoke(function, body: body);
        return Map<String, dynamic>.from(r.data as Map);
      });

  @override
  Stream<void> changes(String table) {
    late final sb.RealtimeChannel channel;
    late final StreamController<void> out;
    out = StreamController<void>.broadcast(
      onListen: () {
        channel = _client
            .channel('public:$table')
            .onPostgresChanges(
              event: sb.PostgresChangeEvent.all,
              schema: 'public',
              table: table,
              callback: (_) => out.add(null),
            )
            .subscribe();
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return out.stream;
  }
}

/// Database errors in words a person can act on. Row-level security and the rules in the
/// migrations raise these.
String explainDbError(String message, String? code) {
  if (message.contains('locked')) {
    return 'Your workspace is locked. Renew the plan to make changes.';
  }
  if (code == '42501' || message.contains('row-level security')) {
    return 'You do not have permission to do that.';
  }
  if (code == '23505') return 'That already exists. Check for a duplicate.';
  if (code == '23503') return 'This is still used elsewhere, so it cannot be removed.';
  if (code == '22023' || code == 'P0001' || code == 'P0002') return message;
  if (code == '23514') return 'Some details are not valid. Check the form and try again.';
  return 'Something went wrong. Try again in a moment.';
}

String explainAuthError(String message, String? status, [String? code]) {
  switch (code) {
    case 'email_address_invalid':
      return 'This email address cannot be used. Check it, or use a different one.';
    case 'email_address_not_authorized':
      return 'Emails cannot be sent to this address yet. Use a different email or try again later.';
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return 'Too many attempts. Wait a minute and try again.';
    case 'user_already_exists':
    case 'email_exists':
      return 'An account with this email already exists. Sign in instead.';
    case 'weak_password':
      return 'Choose a stronger password: at least 8 characters, not a common one.';
    case 'invalid_credentials':
      return 'That email and password do not match.';
    case 'email_not_confirmed':
      return 'Confirm your email first. Check your inbox for the link.';
  }
  final m = message.toLowerCase();
  if (m.contains('invalid login')) return 'That email and password do not match.';
  if (m.contains('email not confirmed')) {
    return 'Confirm your email first. Check your inbox for the link.';
  }
  if (m.contains('already registered')) {
    return 'An account with this email already exists. Sign in instead.';
  }
  if (m.startsWith('password should')) return message;
  if (status == '429') return 'Too many attempts. Wait a minute and try again.';
  return 'Could not sign in right now. Try again in a moment.';
}
