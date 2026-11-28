import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Links Google or Apple to the account after the user is checked again with
/// `User.reauthenticationMethod` for the providers offered on this device,
/// because the provider sign-in proves only the new method, not the account
/// (PRF-16). `password` is used when that method is the password. Sends
/// `account_linked` (AUTH-19).
@injectable
class LinkSignInMethodUseCase
    implements
        UseCase<
          void,
          ({
            SignInMethod method,
            String? password,
            Set<SignInMethod> offeredProviders,
          })
        > {
  LinkSignInMethodUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<void>> call(
    ({
      SignInMethod method,
      String? password,
      Set<SignInMethod> offeredProviders,
    })
    params,
  ) async {
    final linkMethod = switch (params.method) {
      SignInMethod.google => _repository.linkGoogle,
      SignInMethod.apple => _repository.linkApple,
      // A password is added, not linked (PRF-17).
      SignInMethod.password => null,
    };
    final user = await _repository.authStateChanges().first;
    if (user == null || linkMethod == null) {
      return const Err(Failure.auth(AuthFailureReason.unknown));
    }

    final reauthentication = await _repository.reauthenticate(
      user.reauthenticationMethod(offeredProviders: params.offeredProviders),
      password: params.password,
    );
    if (reauthentication is Err<void>) return reauthentication;

    final link = await linkMethod();
    if (link is Ok<void>) {
      unawaited(
        _analytics.logEvent(
          AnalyticsEvent.accountLinked(method: params.method),
        ),
      );
    }
    return link;
  }
}
