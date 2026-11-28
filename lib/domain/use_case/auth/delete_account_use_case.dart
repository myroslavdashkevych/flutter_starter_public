import 'dart:async';

import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:flutter_starter/domain/repository/favorite_repository.dart';
import 'package:injectable/injectable.dart';

/// Deletes the account only after the user is checked again with
/// `User.reauthenticationMethod` for the providers offered on this device
/// (PRF-5): an Apple check also revokes the app's Apple token (PRF-10), and
/// `password` is used when the method is the password. Then deletes the
/// user's favorites.
@injectable
class DeleteAccountUseCase
    implements
        UseCase<
          void,
          ({String? password, Set<SignInMethod> offeredProviders})
        > {
  DeleteAccountUseCase(
    this._repository,
    this._favoriteRepository,
    this._analytics,
  );

  final AuthRepository _repository;
  final FavoriteRepository _favoriteRepository;
  final AnalyticsRepository _analytics;

  @override
  Future<Result<void>> call(
    ({String? password, Set<SignInMethod> offeredProviders}) params,
  ) async {
    // Deleting the account ends the session, so the user is read before it.
    final user = await _repository.authStateChanges().first;
    if (user == null) return const Err(Failure.auth(AuthFailureReason.unknown));

    final method = user.reauthenticationMethod(
      offeredProviders: params.offeredProviders,
    );
    final reauthentication = await _repository.reauthenticate(
      method,
      password: params.password,
      revokeAppleToken: method == SignInMethod.apple,
    );
    if (reauthentication is Err<void>) return reauthentication;

    final deletion = await _repository.deleteAccount();
    if (deletion is Err<void>) return deletion;
    unawaited(_analytics.logEvent(const AnalyticsEvent.accountDeleted()));

    // The repository logs a failure; the account is already gone either way.
    await _favoriteRepository.clearForUser(user.id);
    return deletion;
  }
}
