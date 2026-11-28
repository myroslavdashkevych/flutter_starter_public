import 'dart:async';

import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:flutter_starter/domain/use_case/auth/drop_pending_sign_in_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/link_pending_sign_in_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_in_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_in_with_apple_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_in_with_google_use_case.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_bloc.dart';
import 'package:mocktail/mocktail.dart';

import 'fake_analytics_repository.dart';
import 'mock.dart';

const testUser = User(
  id: 'user-1',
  email: 'user@example.com',
  signInMethods: {SignInMethod.password},
);

/// A [SignInBloc] with the real use cases over [repository].
SignInBloc signInBloc(
  AuthRepository repository, {
  AnalyticsRepository? analytics,
}) {
  final analyticsRepository = analytics ?? FakeAnalyticsRepository();
  // The Bloc drops a pending sign-in when it closes (AUTH-18).
  if (repository is MockAuthRepository) {
    when(repository.dropPendingSignIn).thenAnswer((_) async => const Ok(null));
  }
  return SignInBloc(
    SignInUseCase(repository, analyticsRepository),
    SignInWithGoogleUseCase(repository, analyticsRepository),
    SignInWithAppleUseCase(repository, analyticsRepository),
    LinkPendingSignInUseCase(repository, analyticsRepository),
    DropPendingSignInUseCase(repository),
  );
}

/// An auth state that, like Firebase, gives every new listener the current
/// user first, then every change.
class TestAuthState {
  TestAuthState([this.user]);

  User? user;
  final _changes = StreamController<User?>.broadcast();

  bool get hasListener => _changes.hasListener;

  void set(User? value) {
    user = value;
    _changes.add(value);
  }

  MockAuthRepository repository() {
    final repository = MockAuthRepository();
    when(repository.authStateChanges).thenAnswer(
      (_) => Stream.multi((listener) {
        listener.add(user);
        final subscription = _changes.stream.listen(listener.add);
        listener.onCancel = subscription.cancel;
      }),
    );
    return repository;
  }

  Future<void> close() => _changes.close();
}

MockAuthRepository signedInAuthRepository() {
  final repository = MockAuthRepository();
  when(repository.authStateChanges)
      .thenAnswer((_) => Stream<User?>.value(testUser));
  return repository;
}
