import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Signs in with email and password and sends the sign-in event when it
/// succeeds (AUTH-8).
@injectable
class SignInUseCase
    implements UseCase<User, ({String email, String password})> {
  SignInUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<User>> call(({String email, String password}) params) async {
    final result = await _repository.signIn(
      email: params.email,
      password: params.password,
    );
    if (result is Ok) {
      unawaited(
        _analytics.logEvent(
          const AnalyticsEvent.signedIn(method: SignInMethod.password),
        ),
      );
    }
    return result;
  }
}
