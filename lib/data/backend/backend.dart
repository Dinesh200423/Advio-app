import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The signed-in login, as far as the app needs to know.
class AuthUser {
  const AuthUser({required this.id, required this.email, required this.confirmed, this.name});
  final String id;
  final String email;
  final bool confirmed;
  final String? name;
}

/// A failure with a message that is safe to show the person.
class BackendFailure implements Exception {
  const BackendFailure(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}

/// Everything the app asks of the server. [SupabaseBackend] is the real one; tests use a fake.
/// The demo workspace never touches it.
abstract class Backend {
  // Auth
  AuthUser? get currentUser;
  Stream<AuthUser?> get authChanges;
  Future<AuthUser?> signIn({required String email, required String password});

  /// Returns the user if they are signed in straight away (email confirmation off), else null.
  Future<AuthUser?> signUp({required String name, required String email, required String password});
  Future<void> resendConfirmation(String email);
  Future<void> sendPasswordReset(String email);

  /// Fires when a password-reset link has opened the app and signed the person in for it.
  Stream<void> get passwordRecovery;
  Future<void> updatePassword(String password);
  Future<void> signOut();

  // Data
  Future<List<Map<String, dynamic>>> select(
    String table, {
    String columns = '*',
    Map<String, Object> match = const {},
    String? orderBy,
    bool ascending = false,
  });
  Future<Map<String, dynamic>> insert(
    String table,
    Map<String, dynamic> row, {
    String columns = '*',
  });
  Future<Map<String, dynamic>> update(
    String table,
    String id,
    Map<String, dynamic> patch, {
    String columns = '*',
  });
  Future<void> updateWhere(String table, Map<String, Object> match, Map<String, dynamic> patch);
  Future<void> delete(String table, String id);
  Future<dynamic> rpc(String function, [Map<String, dynamic> params = const {}]);

  // Files (private storage buckets)
  Future<void> uploadFile(String bucket, String path, Uint8List bytes, String contentType);
  Future<Uint8List> downloadFile(String bucket, String path);
  Future<void> removeFile(String bucket, String path);

  /// Calls an Edge Function as the signed-in person.
  Future<Map<String, dynamic>> invoke(String function, Map<String, dynamic> body);

  /// Fires whenever a row this person can see changes in [table].
  Stream<void> changes(String table);
}

/// Null unless the app was built with a Supabase project (see main.dart).
final backendProvider = Provider<Backend?>((_) => null);
