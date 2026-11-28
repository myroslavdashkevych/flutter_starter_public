import 'dart:async';

import 'package:flutter_starter/domain/use_case/crash_reporting/record_error_use_case.dart';
import 'package:talker/talker.dart';

/// Forwards what `talker.handle` catches as non-fatal reports.
///
/// `onLog` stays empty, so `talker.error` is not forwarded. An error in a Bloc
/// handler goes through `talker.error` in `TalkerBlocObserver` and is then
/// rethrown to `PlatformDispatcher.onError`, which reports it.
class CrashReportingTalkerObserver extends TalkerObserver {
  const CrashReportingTalkerObserver(this._recordError);

  final RecordErrorUseCase _recordError;

  @override
  void onError(TalkerError err) => unawaited(
    _recordError((
      error: err.error ?? err,
      stackTrace: err.stackTrace,
      reason: err.message,
      information: const [],
      fatal: false,
    )),
  );

  @override
  void onException(TalkerException err) => unawaited(
    _recordError((
      error: err.exception ?? err,
      stackTrace: err.stackTrace,
      reason: err.message,
      information: const [],
      fatal: false,
    )),
  );
}
