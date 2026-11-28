import 'package:flutter_starter/domain/_shared/base/use_case/stream_use_case.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Emits each time iOS reports a revoked Apple credential (AUTH-21).
@injectable
class WatchAppleCredentialRevocationsUseCase
    implements StreamUseCase<void, ()> {
  WatchAppleCredentialRevocationsUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Stream<void> call(() params) => _repository.appleCredentialRevocations();
}
