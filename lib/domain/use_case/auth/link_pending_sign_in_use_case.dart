import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Links the pending Google or Apple sign-in after the user signed in with
/// the account's own method, and returns the linked method, or null when
/// nothing was linked (AUTH-17, AUTH-18). Sends `account_linked` (AUTH-19).
@injectable
class LinkPendingSignInUseCase implements UseCase<SignInMethod?, ()> {
  LinkPendingSignInUseCase(this._repository, this._analytics);

  final AuthRepository _repository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<SignInMethod?>> call(() params) async {
    final result = await _repository.linkPendingSignIn();
    if (result case Ok(value: final method?)) {
      unawaited(
        _analytics.logEvent(AnalyticsEvent.accountLinked(method: method)),
      );
    }
    return result;
  }
}
