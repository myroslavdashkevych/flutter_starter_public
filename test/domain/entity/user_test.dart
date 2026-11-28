import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// As on iOS with Apple on, and as on Android (AUTH-9).
  const iOS = {SignInMethod.apple, SignInMethod.google};
  const android = {SignInMethod.google};

  SignInMethod methodFor(
    Set<SignInMethod> methods,
    Set<SignInMethod> offered,
  ) => User(
    id: 'user-1',
    signInMethods: methods,
  ).reauthenticationMethod(offeredProviders: offered);

  group('reauthenticationMethod', () {
    test('PRF-5.3: Apple first where Apple is offered', () {
      expect(
        methodFor({SignInMethod.password, SignInMethod.apple}, iOS),
        SignInMethod.apple,
      );
    });

    test('PRF-5.4: the password where Apple is not offered', () {
      expect(
        methodFor({SignInMethod.password, SignInMethod.apple}, android),
        SignInMethod.password,
      );
    });

    test(
      'PRF-5.5: Google without Apple on the device and without a password',
      () {
        expect(
          methodFor({SignInMethod.google, SignInMethod.apple}, android),
          SignInMethod.google,
        );
      },
    );

    test('PRF-5.2: the password before Google', () {
      expect(
        methodFor({SignInMethod.password, SignInMethod.google}, iOS),
        SignInMethod.password,
      );
    });

    test('Apple alone stays Apple, also where it is not offered', () {
      expect(methodFor({SignInMethod.apple}, android), SignInMethod.apple);
    });
  });
}
