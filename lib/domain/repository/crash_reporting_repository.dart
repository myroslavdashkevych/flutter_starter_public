import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';

abstract interface class CrashReportingRepository {
  /// Turns sending crash reports on or off.
  Future<Result<void>> setCollectionEnabled(bool enabled);

  /// Links the next reports to [id]; null clears the link.
  Future<Result<void>> setUserId(String? id);

  Future<Result<void>> recordError(
    Object error,
    StackTrace? stackTrace, {
    String? reason,
    Iterable<Object> information = const [],
    bool fatal = false,
  });
}
