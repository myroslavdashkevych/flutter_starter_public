import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Sends the link that changes the account's email to [newEmail] after the
/// user is checked again with the current password; only an account with a
/// password changes its email (PRF-20, PRF-22). Sends
/// `email_change_requested` (AUTH-20).
@injectable
class ChangeEmailUseCase
    implements
        UseCase<
          void,
          ({String currentPassword, String newEmail, String languageCode})
        > {
  ChangeEmailUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<void>> call(
    ({String currentPassword, String newEmail, String languageCode}) params,
  ) async {
    final user = await _repository.authStateChanges().first;
    if (user == null ||
        user.email == null ||
        !user.signInMethods.contains(SignInMethod.password)) {
      return const Err(Failure.auth(AuthFailureReason.unknown));
    }

    final reauthentication = await _repository.reauthenticate(
      SignInMethod.password,
      password: params.currentPassword,
    );
    if (reauthentication is Err<void>) return reauthentication;

    final result = await _repository.sendEmailChangeLink(
      newEmail: params.newEmail,
      languageCode: params.languageCode,
    );
    if (result is Ok<void>) {
      unawaited(
        _analytics.logEvent(const AnalyticsEvent.emailChangeRequested()),
      );
    }
    return result;
  }
}
