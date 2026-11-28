import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Adds a password for the account's email after the user is checked again
/// with `User.reauthenticationMethod` for the providers offered on this
/// device: Apple or Google, since the account has no password yet (PRF-17).
/// Sends `account_linked` (AUTH-19).
@injectable
class AddPasswordUseCase
    implements
        UseCase<void, ({String password, Set<SignInMethod> offeredProviders})> {
  AddPasswordUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<void>> call(
    ({String password, Set<SignInMethod> offeredProviders}) params,
  ) async {
    final user = await _repository.authStateChanges().first;
    if (user == null ||
        user.email == null ||
        user.signInMethods.contains(SignInMethod.password)) {
      return const Err(Failure.auth(AuthFailureReason.unknown));
    }

    final reauthentication = await _repository.reauthenticate(
      user.reauthenticationMethod(offeredProviders: params.offeredProviders),
    );
    if (reauthentication is Err<void>) return reauthentication;

    final result = await _repository.addPassword(password: params.password);
    if (result is Ok<void>) {
      unawaited(
        _analytics.logEvent(
          const AnalyticsEvent.accountLinked(method: SignInMethod.password),
        ),
      );
    }
    return result;
  }
}
