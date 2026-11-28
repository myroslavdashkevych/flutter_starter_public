import 'package:flutter_starter/data/analytics/mapper/analytics_event_mapper.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectMapped(
    AnalyticsEvent event,
    String name, [
    Map<String, Object>? parameters,
  ]) {
    final firebase = event.toFirebase();
    expect(firebase.name, name);
    expect(firebase.parameters, parameters);
  }

  group('OBS-5.1: an event maps to its Firebase name and parameters', () {
    test('AUTH-8.1, AUTH-8.2, AUTH-8.5: login, sign_up and password_reset_requested', () {
      for (final method in SignInMethod.values) {
        expectMapped(AnalyticsEvent.signedIn(method: method), 'login', {
          'method': method.name,
        });
        expectMapped(AnalyticsEvent.signedUp(method: method), 'sign_up', {
          'method': method.name,
        });
      }
      expect(SignInMethod.values.map((method) => method.name), [
        'password',
        'google',
        'apple',
      ]);
      expectMapped(
        const AnalyticsEvent.passwordResetRequested(),
        'password_reset_requested',
      );
    });

    test('CHR-17.1: search with the search term', () {
      expectMapped(const AnalyticsEvent.searched(term: 'rick'), 'search', {
        'search_term': 'rick',
      });
    });

    test('CHR-18.1: select_content with the character', () {
      expectMapped(
        const AnalyticsEvent.characterOpened(characterId: 5),
        'select_content',
        {'content_type': 'character', 'item_id': '5'},
      );
    });

    test('PRF-8.1: account_deleted', () {
      expectMapped(const AnalyticsEvent.accountDeleted(), 'account_deleted');
    });

    test('AUTH-20.1, AUTH-20.2: password_changed and email_change_requested have no '
        'parameters', () {
      expectMapped(
        const AnalyticsEvent.passwordChanged(),
        'password_changed',
        null,
      );
      expectMapped(
        const AnalyticsEvent.emailChangeRequested(),
        'email_change_requested',
        null,
      );
    });

    test('AUTH-19.1, AUTH-19.2: account_linked and account_unlinked with the method', () {
      expectMapped(
        const AnalyticsEvent.accountLinked(method: SignInMethod.google),
        'account_linked',
        {'method': 'google'},
      );
      expectMapped(
        const AnalyticsEvent.accountUnlinked(method: SignInMethod.apple),
        'account_unlinked',
        {'method': 'apple'},
      );
    });

    test('FAV-11.1, FAV-11.2: add_to_wishlist and remove_from_wishlist with the character id', () {
      expectMapped(
        const AnalyticsEvent.favoriteAdded(characterId: 5),
        'add_to_wishlist',
        {'item_id': '5'},
      );
      expectMapped(
        const AnalyticsEvent.favoriteRemoved(characterId: 5),
        'remove_from_wishlist',
        {'item_id': '5'},
      );
    });
  });
}
