import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/crash_reporting_repository.dart';
import 'package:injectable/injectable.dart';

/// Sets the user id of later crash reports; null clears it (OBS-2).
@injectable
class SetCrashReportingUserUseCase
    implements UseCase<void, ({String? userId})> {
  SetCrashReportingUserUseCase(this._crashReporting);

  final CrashReportingRepository _crashReporting;

  @override
  Future<Result<void>> call(({String? userId}) params) =>
      _crashReporting.setUserId(params.userId);
}
