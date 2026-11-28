import 'package:flutter_starter/domain/_shared/base/use_case/use_case.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';
import 'package:injectable/injectable.dart';

/// Sends the character-opened event (CHR-18). The caller decides when: on opening,
/// not on a retry.
@injectable
class TrackCharacterOpenedUseCase
    implements UseCase<void, ({int characterId})> {
  TrackCharacterOpenedUseCase(this._analytics);

  final AnalyticsRepository _analytics;

  @override
  Future<Result<void>> call(({int characterId}) params) => _analytics.logEvent(
    AnalyticsEvent.characterOpened(characterId: params.characterId),
  );
}
