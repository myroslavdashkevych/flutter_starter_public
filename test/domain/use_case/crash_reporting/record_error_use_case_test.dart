import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/use_case/crash_reporting/record_error_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helper/fake_crash_reporting_repository.dart';

void main() {
  test('OBS-1.1: reports the error with its reason and fatal flag', () async {
    final crashReporting = FakeCrashReportingRepository();
    final error = StateError('boom');

    final result = await RecordErrorUseCase(crashReporting)((
      error: error,
      stackTrace: StackTrace.empty,
      reason: 'While testing',
      information: const [],
      fatal: true,
    ));

    expect(result, isA<Ok<void>>());
    expect(crashReporting.reports.single.error, same(error));
    expect(crashReporting.reports.single.reason, 'While testing');
    expect(crashReporting.reports.single.fatal, isTrue);
  });
}
