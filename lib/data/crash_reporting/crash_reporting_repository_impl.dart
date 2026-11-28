import 'package:flutter_starter/data/crash_reporting/data_source/crash_reporting_firebase_data_source.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/crash_reporting_repository.dart';
import 'package:injectable/injectable.dart';
import 'package:talker/talker.dart';

/// A failure to report is logged with `talker.error`, which does not reach
/// the crash reporter, so it cannot loop.
@LazySingleton(as: CrashReportingRepository)
class CrashReportingRepositoryImpl implements CrashReportingRepository {
  CrashReportingRepositoryImpl(this._dataSource, this._talker);

  final CrashReportingFirebaseDataSource _dataSource;
  final Talker _talker;

  @override
  Future<Result<void>> setCollectionEnabled(bool enabled) =>
      _guard(() => _dataSource.setCollectionEnabled(enabled));

  @override
  Future<Result<void>> setUserId(String? id) =>
      _guard(() => _dataSource.setUserId(id));

  @override
  Future<Result<void>> recordError(
    Object error,
    StackTrace? stackTrace, {
    String? reason,
    Iterable<Object> information = const [],
    bool fatal = false,
  }) => _guard(
    () => _dataSource.recordError(
      error,
      stackTrace,
      reason: reason,
      information: information,
      fatal: fatal,
    ),
  );

  Future<Result<void>> _guard(Future<void> Function() call) async {
    try {
      await call();
      return const Ok(null);
    } on Object catch (error, stackTrace) {
      _talker.error('Could not reach Crashlytics', error, stackTrace);
      return const Err(Failure.unexpected());
    }
  }
}
