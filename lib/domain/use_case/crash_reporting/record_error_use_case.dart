import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/crash_reporting_repository.dart';
import 'package:injectable/injectable.dart';

/// Reports an error to crash reporting (OBS-1).
@injectable
class RecordErrorUseCase
    implements
        UseCase<
          void,
          ({
            Object error,
            StackTrace? stackTrace,
            String? reason,
            Iterable<Object> information,
            bool fatal,
          })
        > {
  RecordErrorUseCase(this._crashReporting);

  final CrashReportingRepository _crashReporting;

  @override
  Future<Result<void>> call(
    ({
      Object error,
      StackTrace? stackTrace,
      String? reason,
      Iterable<Object> information,
      bool fatal,
    })
    params,
  ) => _crashReporting.recordError(
    params.error,
    params.stackTrace,
    reason: params.reason,
    information: params.information,
    fatal: params.fatal,
  );
}
