import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_starter/data/auth/data_source/auth_firebase_data_source.dart';
import 'package:flutter_starter/data/auth/data_source/auth_firebase_exception.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/mock.dart';

void main() {
  late MockFirebaseAuth auth;
  late AuthFirebaseDataSource dataSource;

  setUp(() {
    auth = MockFirebaseAuth();
    dataSource = AuthFirebaseDataSource(auth);
  });

  group('errors', () {
    test('a Firebase error leaves as AuthFirebaseException with its failure '
        'and code', () async {
      when(auth.signOut)
          .thenThrow(FirebaseAuthException(code: 'network-request-failed'));

      await expectLater(
        dataSource.signOut(),
        throwsA(
          isA<AuthFirebaseException>()
              .having((e) => e.failure, 'failure', const Failure.network())
              .having((e) => e.code, 'code', 'network-request-failed'),
        ),
      );
    });

    test('a call that needs a signed-in user fails as an unknown auth failure '
        'without one', () async {
      when(() => auth.currentUser).thenReturn(null);

      await expectLater(
        dataSource.updatePassword('secret'),
        throwsA(
          isA<AuthFirebaseException>()
              .having(
                (e) => e.failure,
                'failure',
                const Failure.auth(AuthFailureReason.unknown),
              )
              .having((e) => e.code, 'code', 'no-current-user'),
        ),
      );
    });

    test('a password call fails as an unknown auth failure for a user without '
        'an email', () async {
      final user = MockFirebaseUser();
      when(() => auth.currentUser).thenReturn(user);
      when(() => user.email).thenReturn(null);

      await expectLater(
        dataSource.reauthenticate(password: 'secret'),
        throwsA(
          isA<AuthFirebaseException>()
              .having(
                (e) => e.failure,
                'failure',
                const Failure.auth(AuthFailureReason.unknown),
              )
              .having((e) => e.code, 'code', 'no-email'),
        ),
      );
    });

    test('other errors pass through', () async {
      when(auth.signOut).thenThrow(StateError('boom'));

      await expectLater(dataSource.signOut(), throwsA(isA<StateError>()));
    });

    test(
      'AUTH-7.1: an unknown address in a reset request is not an error',
      () async {
        when(() => auth.setLanguageCode('en')).thenAnswer((_) async {});
        when(() => auth.sendPasswordResetEmail(email: 'user@example.com'))
            .thenThrow(FirebaseAuthException(code: 'user-not-found'));

        await expectLater(
          dataSource.sendPasswordReset(
            email: 'user@example.com',
            languageCode: 'en',
          ),
          completes,
        );
      },
    );
  });

  group('TokenProvider', () {
    test('returns null without a signed-in user', () async {
      when(() => auth.currentUser).thenReturn(null);

      expect(await dataSource.getToken(), isNull);
    });

    test('returns the token of the current user', () async {
      final user = MockFirebaseUser();
      when(() => auth.currentUser).thenReturn(user);
      when(() => user.getIdToken(false)).thenAnswer((_) async => 'token');

      expect(await dataSource.getToken(), 'token');
    });

    test('passes forceRefresh to Firebase', () async {
      final user = MockFirebaseUser();
      when(() => auth.currentUser).thenReturn(user);
      when(() => user.getIdToken(true)).thenAnswer((_) async => 'fresh');

      expect(await dataSource.getToken(forceRefresh: true), 'fresh');
    });

    test('endSession signs out', () async {
      when(auth.signOut).thenAnswer((_) async {});

      await dataSource.endSession();

      verify(auth.signOut).called(1);
    });
  });
}
