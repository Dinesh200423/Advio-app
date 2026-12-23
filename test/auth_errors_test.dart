import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/backend/supabase_backend.dart';

void main() {
  test('server auth errors become messages people can act on', () {
    expect(
      explainAuthError('Email address "x@example.com" is invalid', '400', 'email_address_invalid'),
      contains('cannot be used'),
    );
    expect(
      explainAuthError('Invalid login credentials', '400', 'invalid_credentials'),
      'That email and password do not match.',
    );
    expect(
      explainAuthError('User already registered', '422', 'user_already_exists'),
      contains('already exists'),
    );
    expect(
      explainAuthError('Email rate limit exceeded', '429', 'over_email_send_rate_limit'),
      contains('Too many attempts'),
    );
    expect(
      explainAuthError('Invalid login credentials', '400'),
      'That email and password do not match.',
    );
  });

  test('raw network errors never reach the screen', () {
    final raw =
        "ClientException with SocketException: Failed host lookup, uri=https://x/auth/v1/token?grant_type=password";
    expect(explainAuthError(raw, null), isNot(contains('grant_type')));
    expect(
      explainAuthError('Password should be at least 8 characters.', '422'),
      contains('Password should'),
    );
  });
}
