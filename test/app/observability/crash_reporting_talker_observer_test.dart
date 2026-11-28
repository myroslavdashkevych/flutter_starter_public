import 'package:flutter_starter/app/observability/crash_reporting_talker_observer.dart';
import 'package:flutter_starter/domain/use_case/crash_reporting/record_error_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker/talker.dart';

import '../../helper/fake_crash_reporting_repository.dart';

void main() {
  late FakeCrashReportingRepository crashReporting;
  late Talker talker;

  setUp(() {
    crashReporting = FakeCrashReportingRepository();
    talker = Talker(
      observer: CrashReportingTalkerObserver(
        RecordErrorUseCase(crashReporting),
      ),
      settings: TalkerSettings(useConsoleLogs: false),
    );
  });

  test('OBS-1.1: talker.handle reports an exception as non-fatal', () {
    final exception = Exception('boom');

    talker.handle(exception, StackTrace.current, 'While testing');

    expect(crashReporting.reports, hasLength(1));
    final report = crashReporting.reports.single;
    expect(report.error, same(exception));
    expect(report.reason, 'While testing');
    expect(report.fatal, isFalse);
  });

  test('OBS-1.1: talker.handle reports an Error as non-fatal', () {
    final error = StateError('boom');

    talker.handle(error, StackTrace.current);

    expect(crashReporting.reports.single.error, same(error));
    expect(crashReporting.reports.single.fatal, isFalse);
  });

  test(
    'talker.error is not reported, so errors reported elsewhere stay single',
    () {
      talker.error('Bloc', StateError('boom'), StackTrace.current);

      expect(crashReporting.reports, isEmpty);
    },
  );
}
