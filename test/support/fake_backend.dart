import 'dart:async';
import 'dart:typed_data';

import 'package:freelance_os/data/backend/backend.dart';

/// An in-memory server for tests. Behaves like the real one where the app depends on it:
/// ids are kept, quotation and invoice numbers are assigned, created_at is filled in, and a
/// table can be told to refuse writes.
class FakeBackend implements Backend {
  FakeBackend({this.user});

  AuthUser? user;
  final tables = <String, List<Map<String, dynamic>>>{};
  final calls = <String>[];
  final refuse = <String>{};
  final rpcResults = <String, dynamic Function(Map<String, dynamic>)>{};
  bool confirmOnSignUp = false;
  final _auth = StreamController<AuthUser?>.broadcast();
  final _changes = <String, StreamController<void>>{};
  int _numbers = 0;

  List<Map<String, dynamic>> table(String name) => tables.putIfAbsent(name, () => []);

  /// Simulates someone else changing [table] (a realtime event).
  void touch(String table) => _changes[table]?.add(null);

  @override
  AuthUser? get currentUser => user;

  @override
  Stream<AuthUser?> get authChanges => _auth.stream;

  @override
  Future<AuthUser?> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    if (password != 'right-password') {
      throw const BackendFailure('That email and password do not match.');
    }
    user = AuthUser(id: 'user-1', email: email, confirmed: true);
    return user;
  }

  @override
  Future<AuthUser?> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    calls.add('signUp:$email');
    if (!confirmOnSignUp) return null;
    user = AuthUser(id: 'user-1', email: email, confirmed: true, name: name);
    return user;
  }

  @override
  Future<void> resendConfirmation(String email) async => calls.add('resend:$email');

  @override
  Future<void> sendPasswordReset(String email) async => calls.add('reset:$email');

  final recovery = StreamController<void>.broadcast();

  @override
  Stream<void> get passwordRecovery => recovery.stream;

  @override
  Future<void> updatePassword(String password) async => calls.add('updatePassword');

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    user = null;
  }

  @override
  Future<List<Map<String, dynamic>>> select(
    String table, {
    String columns = '*',
    Map<String, Object> match = const {},
    String? orderBy,
    bool ascending = false,
  }) async {
    calls.add('select:$table');
    return [
      for (final r in this.table(table))
        if (match.entries.every((m) => r[m.key] == m.value)) {...r},
    ];
  }

  @override
  Future<Map<String, dynamic>> insert(
    String table,
    Map<String, dynamic> row, {
    String columns = '*',
  }) async {
    calls.add('insert:$table');
    await Future<void>.delayed(Duration.zero);
    if (refuse.contains(table)) {
      throw const BackendFailure('You do not have permission to do that.');
    }
    final stored = {
      'id': row['id'] ?? 'gen-${this.table(table).length + 1}',
      'created_at': '2026-12-23T10:00:00Z',
      ...row,
      if (table == 'quotations') 'number': 'QT-${(++_numbers).toString().padLeft(4, '0')}',
      if (table == 'invoices') 'number': 'INV-${(++_numbers).toString().padLeft(4, '0')}',
    };
    this.table(table).add(stored);
    return {...stored};
  }

  @override
  Future<Map<String, dynamic>> update(
    String table,
    String id,
    Map<String, dynamic> patch, {
    String columns = '*',
  }) async {
    calls.add('update:$table');
    await Future<void>.delayed(Duration.zero);
    if (refuse.contains(table)) {
      throw const BackendFailure('You do not have permission to do that.');
    }
    final row = this.table(table).firstWhere((r) => r['id'] == id);
    row.addAll(patch);
    return {...row};
  }

  @override
  Future<void> updateWhere(
    String table,
    Map<String, Object> match,
    Map<String, dynamic> patch,
  ) async {
    calls.add('updateWhere:$table');
    for (final r in this.table(table)) {
      if (match.entries.every((m) => r[m.key] == m.value)) r.addAll(patch);
    }
  }

  @override
  Future<void> delete(String table, String id) async {
    calls.add('delete:$table');
    await Future<void>.delayed(Duration.zero);
    if (refuse.contains(table)) {
      throw const BackendFailure('You do not have permission to delete this.');
    }
    this.table(table).removeWhere((r) => r['id'] == id);
  }

  @override
  Future<dynamic> rpc(String function, [Map<String, dynamic> params = const {}]) async {
    calls.add('rpc:$function');
    final handler = rpcResults[function];
    if (handler == null) throw BackendFailure('No fake for $function');
    return handler(params);
  }

  final files = <String, Uint8List>{};

  @override
  Future<void> uploadFile(String bucket, String path, Uint8List bytes, String contentType) async {
    calls.add('upload:$bucket/$path');
    if (refuse.contains('files')) {
      throw const BackendFailure(
        'Could not save the picture. Check your connection and try again.',
      );
    }
    files['$bucket/$path'] = bytes;
  }

  @override
  Future<Uint8List> downloadFile(String bucket, String path) async {
    calls.add('download:$bucket/$path');
    return files['$bucket/$path'] ?? (throw const BackendFailure('Not found'));
  }

  @override
  Future<void> removeFile(String bucket, String path) async {
    calls.add('remove:$bucket/$path');
    files.remove('$bucket/$path');
  }

  @override
  Future<Map<String, dynamic>> invoke(String function, Map<String, dynamic> body) async {
    calls.add('invoke:$function:${body['email']}');
    final handler = rpcResults[function];
    if (handler == null) throw BackendFailure('No fake for $function');
    return Map<String, dynamic>.from(handler(body) as Map);
  }

  @override
  Stream<void> changes(String table) =>
      _changes.putIfAbsent(table, StreamController<void>.broadcast).stream;
}

/// A server with one business, its owner signed in, and a trial running.
FakeBackend signedInOwner() {
  final b = FakeBackend(
    user: const AuthUser(id: 'user-1', email: 'asha@example.com', confirmed: true),
  );
  b.table('businesses').add({
    'id': 'biz-1',
    'name': 'Asha Photography',
    'type': 'Photography studio',
    'currency': 'INR',
    'timezone': 'Asia/Kolkata',
    'email': 'asha@example.com',
    'phone': '',
    'address': '',
    'tax_label': 'GST',
    'tax_rate': 18,
    'quote_prefix': 'QT',
    'invoice_prefix': 'INV',
    'terms': '',
  });
  b.table('members').add({
    'id': 'm-owner',
    'business_id': 'biz-1',
    'user_id': 'user-1',
    'name': 'Asha Nair',
    'email': 'asha@example.com',
    'phone': '',
    'role': 'owner',
    'active': true,
    'created_at': '2026-12-20T10:00:00Z',
  });
  b.table('subscriptions').add({
    'business_id': 'biz-1',
    'state': 'trialing',
    'trial_ends_at': DateTime.now().add(const Duration(days: 5)).toUtc().toIso8601String(),
    'renews_at': null,
  });
  return b;
}
