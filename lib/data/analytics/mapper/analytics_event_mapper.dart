import 'package:flutter_starter/domain/entity/analytics_event.dart';

extension AnalyticsEventToFirebaseMapper on AnalyticsEvent {
  /// The Firebase event name and parameters: standard GA4 events where one
  /// fits.
  ({String name, Map<String, Object>? parameters}) toFirebase() =>
      switch (this) {
        SignedInAnalyticsEvent(:final method) => (
          name: 'login',
          parameters: {'method': method.name},
        ),
        SignedUpAnalyticsEvent(:final method) => (
          name: 'sign_up',
          parameters: {'method': method.name},
        ),
        PasswordResetRequestedAnalyticsEvent() => (
          name: 'password_reset_requested',
          parameters: null,
        ),
        SearchedAnalyticsEvent(:final term) => (
          name: 'search',
          parameters: {'search_term': term},
        ),
        CharacterOpenedAnalyticsEvent(:final characterId) => (
          name: 'select_content',
          parameters: {'content_type': 'character', 'item_id': '$characterId'},
        ),
        AccountDeletedAnalyticsEvent() => (
          name: 'account_deleted',
          parameters: null,
        ),
        AccountLinkedAnalyticsEvent(:final method) => (
          name: 'account_linked',
          parameters: {'method': method.name},
        ),
        AccountUnlinkedAnalyticsEvent(:final method) => (
          name: 'account_unlinked',
          parameters: {'method': method.name},
        ),
        PasswordChangedAnalyticsEvent() => (
          name: 'password_changed',
          parameters: null,
        ),
        EmailChangeRequestedAnalyticsEvent() => (
          name: 'email_change_requested',
          parameters: null,
        ),
        FavoriteAddedAnalyticsEvent(:final characterId) => (
          name: 'add_to_wishlist',
          parameters: {'item_id': '$characterId'},
        ),
        FavoriteRemovedAnalyticsEvent(:final characterId) => (
          name: 'remove_from_wishlist',
          parameters: {'item_id': '$characterId'},
        ),
      };
}
