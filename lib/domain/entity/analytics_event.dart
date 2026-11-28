import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'analytics_event.freezed.dart';

/// A business event sent through `AnalyticsRepository` (doc/spec/architecture.md,
/// Inside `domain`).
@freezed
sealed class AnalyticsEvent with _$AnalyticsEvent {
  /// A sign-in to an existing account succeeded (AUTH-8).
  const factory AnalyticsEvent.signedIn({required SignInMethod method}) =
      SignedInAnalyticsEvent;

  /// A sign-up, or a Google or Apple sign-in that created the account,
  /// succeeded (AUTH-8).
  const factory AnalyticsEvent.signedUp({required SignInMethod method}) =
      SignedUpAnalyticsEvent;

  /// A password reset request succeeded (AUTH-8).
  const factory AnalyticsEvent.passwordResetRequested() =
      PasswordResetRequestedAnalyticsEvent;

  /// The user searched the characters list for [term] (CHR-17).
  const factory AnalyticsEvent.searched({required String term}) =
      SearchedAnalyticsEvent;

  /// The user opened the character [characterId] (CHR-18).
  const factory AnalyticsEvent.characterOpened({required int characterId}) =
      CharacterOpenedAnalyticsEvent;

  /// The account was deleted (PRF-8).
  const factory AnalyticsEvent.accountDeleted() = AccountDeletedAnalyticsEvent;

  /// The sign-in [method] was linked to the account (AUTH-19).
  const factory AnalyticsEvent.accountLinked({required SignInMethod method}) =
      AccountLinkedAnalyticsEvent;

  /// The sign-in [method] was unlinked from the account (AUTH-19).
  const factory AnalyticsEvent.accountUnlinked({required SignInMethod method}) =
      AccountUnlinkedAnalyticsEvent;

  /// The password of the account was changed (AUTH-20).
  const factory AnalyticsEvent.passwordChanged() =
      PasswordChangedAnalyticsEvent;

  /// The link of an email change was sent (AUTH-20).
  const factory AnalyticsEvent.emailChangeRequested() =
      EmailChangeRequestedAnalyticsEvent;

  /// The character [characterId] was added to the favorites (FAV-11).
  const factory AnalyticsEvent.favoriteAdded({required int characterId}) =
      FavoriteAddedAnalyticsEvent;

  /// The character [characterId] was removed from the favorites (FAV-11).
  const factory AnalyticsEvent.favoriteRemoved({required int characterId}) =
      FavoriteRemovedAnalyticsEvent;
}
