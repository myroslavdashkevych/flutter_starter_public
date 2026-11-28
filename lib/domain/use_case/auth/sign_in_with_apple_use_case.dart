import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Signs in with Apple and sends `sign_up` when the sign-in created the
/// account, otherwise `login` (AUTH-8).
@injectable
class SignInWithAppleUseCase implements UseCase<User, ()> {
  SignInWithAppleUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<User>> call(() params) async {
    final result = await _repository.signInWithApple();
    switch (result) {
      case Ok(value: final signIn):
        const method = SignInMethod.apple;
        unawaited(
          _analytics.logEvent(
            signIn.isNewUser
                ? const AnalyticsEvent.signedUp(method: method)
                : const AnalyticsEvent.signedIn(method: method),
          ),
        );
        return Ok(signIn.user);
      case Err(:final failure):
        return Err(failure);
    }
  }
}
