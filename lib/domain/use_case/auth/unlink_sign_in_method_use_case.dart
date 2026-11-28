import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Removes a sign-in method after the user is checked again with that same
/// method; an Apple check also revokes the app's Apple token (PRF-18).
/// [password] is used when the method is the password. The last method is
/// never removed (PRF-15). Sends `account_unlinked` (AUTH-19).
@injectable
class UnlinkSignInMethodUseCase
    implements UseCase<void, ({SignInMethod method, String? password})> {
  UnlinkSignInMethodUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<void>> call(
    ({SignInMethod method, String? password}) params,
  ) async {
    final user = await _repository.authStateChanges().first;
    final methods = user?.signInMethods ?? const {};
    if (!methods.contains(params.method) || methods.length < 2) {
      return const Err(Failure.auth(AuthFailureReason.unknown));
    }

    final reauthentication = await _repository.reauthenticate(
      params.method,
      password: params.password,
      revokeAppleToken: params.method == SignInMethod.apple,
    );
    if (reauthentication is Err<void>) return reauthentication;

    final result = await _repository.unlink(params.method);
    if (result is Ok<void>) {
      unawaited(
        _analytics.logEvent(
          AnalyticsEvent.accountUnlinked(method: params.method),
        ),
      );
    }
    return result;
  }
}
