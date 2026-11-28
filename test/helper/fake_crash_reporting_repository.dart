import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/crash_reporting_repository.dart';

/// Records what is sent, in order.
class FakeCrashReportingRepository implements CrashReportingRepository {
  final reports = <({Object error, String? reason, bool fatal})>[];
  final userIds = <String?>[];
  bool? collectionEnabled;

  @override
  Future<Result<void>> setCollectionEnabled(bool enabled) async {
    collectionEnabled = enabled;
    return const Ok(null);
  }

  @override
  Future<Result<void>> setUserId(String? id) async {
    userIds.add(id);
    return const Ok(null);
  }

  @override
  Future<Result<void>> recordError(
    Object error,
    StackTrace? stackTrace, {
    String? reason,
    Iterable<Object> information = const [],
    bool fatal = false,
  }) async {
    reports.add((error: error, reason: reason, fatal: fatal));
    return const Ok(null);
  }
}
