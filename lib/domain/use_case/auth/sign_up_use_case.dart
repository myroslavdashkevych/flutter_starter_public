import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Creates an account with email and password and sends the sign-up event
/// when it succeeds (AUTH-8). The repository also sends the verification
/// email (AUTH-13).
@injectable
class SignUpUseCase
    implements
        UseCase<User, ({String email, String password, String languageCode})> {
  SignUpUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<User>> call(
    ({String email, String password, String languageCode}) params,
  ) async {
    final result = await _repository.signUp(
      email: params.email,
      password: params.password,
      languageCode: params.languageCode,
    );
    if (result is Ok) {
      unawaited(
        _analytics.logEvent(
          const AnalyticsEvent.signedUp(method: SignInMethod.password),
        ),
      );
    }
    return result;
  }
}
