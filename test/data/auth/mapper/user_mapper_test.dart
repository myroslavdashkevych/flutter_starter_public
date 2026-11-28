import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:flutter_starter/data/auth/mapper/user_mapper.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/mock.dart';

void main() {
  test('a Firebase user maps to User', () {
    final user = MockFirebaseUser();
    when(() => user.uid).thenReturn('user-1');
    when(() => user.email).thenReturn('user@example.com');
    when(() => user.providerData).thenReturn([]);
    when(() => user.emailVerified).thenReturn(true);

    expect(
      user.toEntity(),
      const User(
        id: 'user-1',
        email: 'user@example.com',
        isEmailVerified: true,
      ),
    );
  });

  test('provider ids map to sign-in methods; others are ignored', () {
    final user = MockFirebaseUser();
    when(() => user.uid).thenReturn('user-1');
    when(() => user.email).thenReturn(null);
    when(() => user.emailVerified).thenReturn(false);
    final infos = <UserInfo>[];
    for (final id in ['apple.com', 'google.com', 'password', 'phone']) {
      final info = MockUserInfo();
      when(() => info.providerId).thenReturn(id);
      infos.add(info);
    }
    when(() => user.providerData).thenReturn(infos);

    expect(user.toEntity().signInMethods, {
      SignInMethod.apple,
      SignInMethod.google,
      SignInMethod.password,
    });
  });
}
