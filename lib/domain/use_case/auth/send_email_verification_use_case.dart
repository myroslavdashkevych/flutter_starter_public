import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:injectable/injectable.dart';

/// Sends a new verification email to the current user (PRF-12).
@injectable
class SendEmailVerificationUseCase
    implements UseCase<void, ({String languageCode})> {
  SendEmailVerificationUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<void>> call(({String languageCode}) params) =>
      _repository.sendEmailVerification(languageCode: params.languageCode);
}
