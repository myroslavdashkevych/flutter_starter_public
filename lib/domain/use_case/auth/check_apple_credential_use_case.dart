import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/apple_credential_state.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Checks the Apple credential of a session started with Apple (AUTH-21) and
/// signs the user out when Apple reports it revoked or not found (AUTH-22);
/// returns whether it signed the user out. Any other state or a failed check
/// keeps the session (AUTH-23).
@injectable
class CheckAppleCredentialUseCase implements UseCase<bool, ()> {
  CheckAppleCredentialUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<bool>> call(() params) async {
    final state = await _repository.appleCredentialState();
    switch (state) {
      case Err(:final failure):
        return Err(failure);
      case Ok(
        value: AppleCredentialState.revoked || AppleCredentialState.notFound,
      ):
        return switch (await _repository.signOut()) {
          Ok() => const Ok(true),
          Err(:final failure) => Err(failure),
        };
      case Ok():
        return const Ok(false);
    }
  }
}
