import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Reads the current user again, so a verified email shows (PRF-13).
@injectable
class ReloadUserUseCase implements UseCase<User, ()> {
  ReloadUserUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<User>> call(() params) => _repository.reloadUser();
}
