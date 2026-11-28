import 'package:flutter_starter/data/analytics/data_source/analytics_firebase_data_source.dart';
import 'package:flutter_starter/data/analytics/mapper/analytics_event_mapper.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:injectable/injectable.dart';
import 'package:talker/talker.dart';

@LazySingleton(as: AnalyticsRepository)
class AnalyticsRepositoryImpl implements AnalyticsRepository {
  AnalyticsRepositoryImpl(this._dataSource, this._talker);

  final AnalyticsFirebaseDataSource _dataSource;
  final Talker _talker;

  @override
  Future<Result<void>> setCollectionEnabled(bool enabled) =>
      _guard(() => _dataSource.setCollectionEnabled(enabled));

  @override
  Future<Result<void>> logEvent(AnalyticsEvent event) {
    final (:name, :parameters) = event.toFirebase();
    return _guard(
      () => _dataSource.logEvent(name: name, parameters: parameters),
    );
  }

  @override
  Future<Result<void>> logScreenView(String name) =>
      _guard(() => _dataSource.logScreenView(name));

  Future<Result<void>> _guard(Future<void> Function() call) async {
    try {
      await call();
      return const Ok(null);
    } on Object catch (error, stackTrace) {
      _talker.handle(error, stackTrace, 'Could not send analytics');
      return const Err(Failure.unexpected());
    }
  }
}
