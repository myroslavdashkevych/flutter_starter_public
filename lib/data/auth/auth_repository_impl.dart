import 'package:flutter_starter/data/auth/data_source/auth_apple_data_source.dart';
import 'package:flutter_starter/data/auth/data_source/auth_apple_exception.dart';
import 'package:flutter_starter/data/auth/data_source/auth_firebase_data_source.dart';
import 'package:flutter_starter/data/auth/data_source/auth_firebase_exception.dart';
import 'package:flutter_starter/data/auth/data_source/auth_google_data_source.dart';
import 'package:flutter_starter/data/auth/data_source/auth_google_exception.dart';
import 'package:flutter_starter/data/auth/mapper/apple_credential_state_mapper.dart';
import 'package:flutter_starter/data/auth/mapper/provider_sign_in_mapper.dart';
import 'package:flutter_starter/data/auth/mapper/user_mapper.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/apple_credential_state.dart';
import 'package:flutter_starter/domain/entity/provider_sign_in.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';
import 'package:talker/talker.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(
    this._dataSource,
    this._googleDataSource,
    this._appleDataSource,
    this._talker,
  );

  final AuthFirebaseDataSource _dataSource;
  final AuthGoogleDataSource _googleDataSource;
  final AuthAppleDataSource _appleDataSource;
  final Talker _talker;

  @override
  Stream<User?> authStateChanges() =>
      _dataSource.authStateChanges().map((user) => user?.toEntity());

  @override
  Future<Result<User>> signIn({
    required String email,
    required String password,
  }) => _guard(() async {
    final user = await _dataSource.signIn(email: email, password: password);
    return user.toEntity();
  });

  @override
  Future<Result<User>> signUp({
    required String email,
    required String password,
    required String languageCode,
  }) => _guard(() async {
    final user = await _dataSource.signUp(email: email, password: password);
    // The account exists either way; the user can send the email again from
    // the profile (AUTH-13, PRF-12).
    await _logFailure(
      () => _dataSource.sendEmailVerification(languageCode: languageCode),
      'Verification email failed',
    );
    return user.toEntity();
  });

  @override
  Future<Result<ProviderSignIn>> signInWithGoogle() => _guard(() async {
    final idToken = await _googleDataSource.idToken();
    final credential = await _dataSource.signInWithGoogleIdToken(idToken);
    return credential.toProviderSignIn();
  });

  @override
  Future<Result<ProviderSignIn>> signInWithApple() => _guard(() async {
    final credential = await _dataSource.signInWithApple();
    return credential.toProviderSignIn();
  });

  @override
  Future<Result<SignInMethod?>> linkPendingSignIn() => _guard(() async {
    final providerId = await _dataSource.linkPending();
    return providerId == null ? null : signInMethodFromProviderId(providerId);
  });

  @override
  Future<Result<void>> dropPendingSignIn() =>
      _guard(() async => _dataSource.dropPending());

  @override
  Future<Result<void>> linkGoogle() => _guard(() async {
    final idToken = await _googleDataSource.idToken();
    await _dataSource.linkWithGoogleIdToken(idToken);
  });

  @override
  Future<Result<void>> linkApple() => _guard(_dataSource.linkWithApple);

  @override
  Future<Result<void>> addPassword({required String password}) =>
      _guard(() => _dataSource.addPassword(password));

  @override
  Future<Result<void>> changePassword({required String password}) =>
      _guard(() => _dataSource.updatePassword(password));

  @override
  Future<Result<void>> sendEmailChangeLink({
    required String newEmail,
    required String languageCode,
  }) => _guard(
    () => _dataSource.verifyBeforeUpdateEmail(
      newEmail: newEmail,
      languageCode: languageCode,
    ),
  );

  @override
  Future<Result<void>> unlink(SignInMethod method) => _guard(() async {
    await _dataSource.unlink(method.toFirebaseProviderId());
    // The method is gone either way; a failed disconnect only leaves the app
    // listed in the user's Google account.
    if (method == SignInMethod.google) {
      await _logFailure(
        _googleDataSource.disconnect,
        'Google disconnect failed',
      );
    }
  });

  @override
  Future<Result<void>> sendPasswordReset({
    required String email,
    required String languageCode,
  }) => _guard(
    () =>
        _dataSource.sendPasswordReset(email: email, languageCode: languageCode),
  );

  @override
  Future<Result<void>> sendEmailVerification({required String languageCode}) =>
      _guard(
        () => _dataSource.sendEmailVerification(languageCode: languageCode),
      );

  @override
  Future<Result<User>> reloadUser() => _guard(() async {
    final user = await _dataSource.reloadUser();
    return user.toEntity();
  });

  @override
  Future<Result<void>> signOut() => _guard(() async {
    final hadGoogle = _currentMethods().contains(SignInMethod.google);
    await _dataSource.signOut();
    // The user is signed out of the app either way; a Google failure only
    // means the chooser may be skipped once.
    if (hadGoogle) {
      await _logFailure(_googleDataSource.signOut, 'Google sign-out failed');
    }
  });

  @override
  Future<Result<AppleCredentialState?>> appleCredentialState() =>
      _guard(() async {
        final userId = await _dataSource.appleSessionUserId();
        if (userId == null) return null;
        final name = await _appleDataSource.credentialState(userId);
        // While Apple answered, the app may have revoked its own Apple token
        // (account deletion, unlinking Apple) or the session may have ended or
        // changed, so the answer counts only for the same Apple session
        // (AUTH-21).
        if (await _dataSource.appleSessionUserId() != userId) return null;
        final state = appleCredentialStateFromName(name);
        if (state == null) {
          throw AuthAppleException(
            const Failure.auth(AuthFailureReason.unknown),
            code: 'state-$name',
          );
        }
        // Migrating the identifier needs a server (AUTH-23).
        if (state == AppleCredentialState.transferred) {
          _talker.warning('Apple credential transferred to another team');
        }
        return state;
      });

  @override
  Stream<void> appleCredentialRevocations() =>
      _appleDataSource.revocations().handleError(
        (Object error, StackTrace stackTrace) =>
            _talker.handle(error, stackTrace, 'Apple revocation stream failed'),
      );

  @override
  Future<Result<void>> reauthenticate(
    SignInMethod method, {
    String? password,
    bool revokeAppleToken = false,
  }) => _guard(() async {
    switch (method) {
      case SignInMethod.password:
        if (password == null) {
          throw ArgumentError.notNull('password');
        }
        await _dataSource.reauthenticate(password: password);
      case SignInMethod.google:
        final idToken = await _googleDataSource.idToken();
        await _dataSource.reauthenticateWithGoogleIdToken(idToken);
      case SignInMethod.apple:
        await _dataSource.reauthenticateWithApple(revoke: revokeAppleToken);
    }
  });

  @override
  Future<Result<void>> deleteAccount() => _guard(() async {
    // Deleting the account removes its methods, so they are read before it.
    final hadGoogle = _currentMethods().contains(SignInMethod.google);
    await _dataSource.deleteAccount();
    if (hadGoogle) {
      await _logFailure(
        _googleDataSource.disconnect,
        'Google disconnect failed',
      );
    }
  });

  Set<SignInMethod> _currentMethods() =>
      _dataSource.currentUser()?.toEntity().signInMethods ?? const {};

  Future<void> _logFailure(Future<void> Function() call, String message) async {
    try {
      await call();
    } on Object catch (error, stackTrace) {
      _talker.handle(error, stackTrace, message);
    }
  }

  Future<Result<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on AuthFirebaseException catch (error, stackTrace) {
      return _failed(error.failure, error, stackTrace);
    } on AuthGoogleException catch (error, stackTrace) {
      return _failed(error.failure, error, stackTrace);
    } on AuthAppleException catch (error, stackTrace) {
      return _failed(error.failure, error, stackTrace);
    } on Object catch (error, stackTrace) {
      _talker.handle(error, stackTrace, 'Unexpected auth error');
      return const Err(Failure.auth(AuthFailureReason.unknown));
    }
  }

  Err<T> _failed<T>(Failure failure, Object error, StackTrace stackTrace) {
    if (failure == const Failure.auth(AuthFailureReason.unknown)) {
      _talker.handle(error, stackTrace, 'Unexpected auth error');
    }
    return Err(failure);
  }
}
