import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/crash_reporting_repository.dart';
import 'package:injectable/injectable.dart';

/// Turns crash reporting collection on or off (SET-7).
@injectable
class SetCrashReportingCollectionUseCase
    implements UseCase<void, ({bool enabled})> {
  SetCrashReportingCollectionUseCase(this._crashReporting);

  final CrashReportingRepository _crashReporting;

  @override
  Future<Result<void>> call(({bool enabled}) params) =>
      _crashReporting.setCollectionEnabled(params.enabled);
}
