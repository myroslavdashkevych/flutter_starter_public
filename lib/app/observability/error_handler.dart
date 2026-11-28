import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_starter/domain/use_case/crash_reporting/record_error_use_case.dart';
import 'package:talker/talker.dart';

/// Reports uncaught errors directly. `talker.error` only adds them to the logs:
/// `CrashReportingTalkerObserver` ignores it, so each error is reported once.
void installErrorHandlers({
  required RecordErrorUseCase recordError,
  required Talker talker,
}) {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    talker.error('Flutter error', details.exception, details.stack);
    unawaited(
      recordError((
        error: details.exception,
        stackTrace: details.stack,
        reason: details.context?.toString(),
        information: details.informationCollector?.call() ?? const [],
        fatal: true,
      )),
    );
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    talker.error('Uncaught error', error, stackTrace);
    unawaited(
      recordError((
        error: error,
        stackTrace: stackTrace,
        reason: null,
        information: const [],
        fatal: true,
      )),
    );
    return true;
  };
}
