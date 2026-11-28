import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // `@example.com` is 12 characters.
  String emailOfLength(int length) => '${'a' * (length - 12)}@example.com';

  test('AUTH-1.2: an email of 254 characters passes, 255 is too long', () {
    expect(validateEmail(emailOfLength(254)), isNull);
    expect(validateEmail(emailOfLength(255)), AuthFieldError.emailTooLong);
  });

  test('AUTH-1.1: an empty or malformed email is rejected', () {
    expect(validateEmail(''), AuthFieldError.emailEmpty);
    expect(validateEmail('user@example'), AuthFieldError.emailInvalid);
  });

  test('AUTH-2.1, AUTH-2.2: a new password of 6 to 128 code points passes', () {
    expect(validateNewPassword('a' * 6), isNull);
    expect(validateNewPassword('a' * 128), isNull);
    // Each emoji is one code point but two UTF-16 code units.
    expect(validateNewPassword('😀' * 128), isNull);
  });

  test('AUTH-2.1, AUTH-2.2: 5 and 129 code points are rejected', () {
    expect(validateNewPassword('a' * 5), AuthFieldError.passwordTooShort);
    expect(validateNewPassword('😀' * 5), AuthFieldError.passwordTooShort);
    expect(validateNewPassword('a' * 129), AuthFieldError.passwordTooLong);
  });

  test('AUTH-2.3, AUTH-2.4: a sign-in password only needs to be non-empty', () {
    expect(validatePassword(''), AuthFieldError.passwordEmpty);
    expect(validatePassword('1'), isNull);
    expect(validatePassword('a' * 200), isNull);
  });
}
