import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:injectable/injectable.dart';

/// Sends `screen_view` with a route name that carries no ids (OBS-3).
@injectable
class TrackScreenViewUseCase implements UseCase<void, ({String name})> {
  TrackScreenViewUseCase(this._analytics);

  final AnalyticsRepository _analytics;

  @override
  Future<Result<void>> call(({String name}) params) =>
      _analytics.logScreenView(params.name);
}
