import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/delete_account_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/reload_user_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/send_email_verification_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_out_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/_shared/l10n/failure_message.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_bloc.dart';
import 'package:flutter_starter/presentation/profile/page/profile_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/accessibility.dart';
import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/fake_favorite_repository.dart';
import '../../../helper/mock.dart';

void main() {
  const password = 'secret1';

  late MockAuthRepository repository;

  late FakeFavoriteRepository favoriteRepository;

  var signInTaps = 0;
  var favoritesTaps = 0;
  var signInMethodsTaps = 0;

  final deleteButton = find.widgetWithText(TextButton, 'Delete');
  final signInButton = find.widgetWithText(FilledButton, 'Sign in');

  setUp(() {
    repository = signedInAuthRepository();
    favoriteRepository = FakeFavoriteRepository();
    signInTaps = 0;
    favoritesTaps = 0;
    signInMethodsTaps = 0;
  });

  /// Both providers by default, as on iOS with Apple on (AUTH-9).
  Future<void> pumpPage(
    WidgetTester tester, {
    ThemeData? theme,
    Set<SignInMethod> providers = const {
      SignInMethod.apple,
      SignInMethod.google,
    },
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider(
          create: (_) => ProfileBloc(
            WatchAuthStateUseCase(repository),
            SignOutUseCase(repository),
            DeleteAccountUseCase(
              repository,
              favoriteRepository,
              FakeAnalyticsRepository(),
            ),
            SendEmailVerificationUseCase(repository),
            ReloadUserUseCase(repository),
          ),
          child: ProfilePage(
            providerMethods: providers,
            onSignIn: () => signInTaps++,
            onFavorites: () => favoritesTaps++,
            onSignInMethods: () => signInMethodsTaps++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openDeleteDialog(WidgetTester tester) async {
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
  }

  testAccessibility(
    (tester, theme, locale) => pumpPage(tester, theme: theme, locale: locale),
  );

  testWidgets('ACC-4.1: the delete dialog does not overflow and keeps its '
      'field and button reachable in landscape at 200% text with the keyboard '
      'open', (tester) async {
    await pumpPage(tester);
    await openDeleteDialog(tester);

    useLandscapeWithKeyboard(tester);
    final field = find.byType(EditableText);
    await tester.showKeyboard(field);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    expect(field.hitTestable(), findsOneWidget);
    expect(deleteButton.hitTestable(), findsOneWidget);
  });

  testWidgets('PRF-3.1: shows the signed-in email and the four entries', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.text(testUser.email!), findsOneWidget);
    expect(signInButton, findsNothing);
    for (final entry in [
      'Favorites',
      'Sign-in methods',
      'Sign out',
      'Delete account',
    ]) {
      expect(find.text(entry), findsOneWidget);
    }
  });

  testWidgets('PRF-14.1: Sign-in methods opens its page', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Sign-in methods'));

    expect(signInMethodsTaps, 1);
  });

  testWidgets('PRF-3.2: a signed-in user opens the favorites', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Favorites'));

    expect(favoritesTaps, 1);
  });

  testWidgets(
    'PRF-1.1: an unknown auth state shows neither form of the profile',
    (tester) async {
      when(repository.authStateChanges)
          .thenAnswer((_) => const Stream<User?>.empty());

      await pumpPage(tester);

      expect(signInButton, findsNothing);
      expect(find.text('Sign out'), findsNothing);
      expect(find.text('Sign in to manage your account.'), findsNothing);
    },
  );

  group('unverified email notice', () {
    final sendAgain = find.text('Send again');
    final check = find.text('I have verified');

    testWidgets('PRF-11.1: a password user with an unverified email sees it', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(sendAgain, findsOneWidget);
      expect(check, findsOneWidget);
    });

    testWidgets('PRF-11.2: a verified email shows no notice', (tester) async {
      when(repository.authStateChanges).thenAnswer(
        (_) => Stream<User?>.value(testUser.copyWith(isEmailVerified: true)),
      );

      await pumpPage(tester);

      expect(sendAgain, findsNothing);
    });

    testWidgets('PRF-11.3: a Google or Apple only user sees no notice', (
      tester,
    ) async {
      when(repository.authStateChanges).thenAnswer(
        (_) => Stream<User?>.value(
          testUser.copyWith(signInMethods: {SignInMethod.google}),
        ),
      );

      await pumpPage(tester);

      expect(sendAgain, findsNothing);
    });

    testWidgets('PRF-12.1: a sent email is confirmed', (tester) async {
      when(() => repository.sendEmailVerification(languageCode: 'en'))
          .thenAnswer((_) async => const Ok(null));
      await pumpPage(tester);

      await tester.tap(sendAgain);
      await tester.pump();

      expect(find.text('Verification email sent'), findsOneWidget);
    });

    testWidgets('PRF-12.2: a failure shows its message', (tester) async {
      const failure = Failure.network();
      when(() => repository.sendEmailVerification(languageCode: 'en'))
          .thenAnswer((_) async => const Err(failure));
      await pumpPage(tester);

      await tester.tap(sendAgain);
      await tester.pump();

      expect(
        find.text(failure.message(lookupAppLocalizations(const Locale('en')))),
        findsOneWidget,
      );
    });

    testWidgets('PRF-13.1: a verified email removes the notice', (
      tester,
    ) async {
      when(
        repository.reloadUser,
      ).thenAnswer((_) async => Ok(testUser.copyWith(isEmailVerified: true)));
      await pumpPage(tester);

      await tester.tap(check);
      await tester.pump();

      expect(sendAgain, findsNothing);
    });

    testWidgets('PRF-13.2: an unverified email says so and keeps the notice', (
      tester,
    ) async {
      when(repository.reloadUser).thenAnswer((_) async => const Ok(testUser));
      await pumpPage(tester);

      await tester.tap(check);
      await tester.pump();

      expect(find.text('Your email is not verified yet'), findsOneWidget);
      expect(sendAgain, findsOneWidget);
    });
  });

  group('guest', () {
    setUp(() {
      when(repository.authStateChanges)
          .thenAnswer((_) => Stream<User?>.value(null));
    });

    testWidgets(
      'FAV-2.2, PRF-2.1: sees the explanation and no account actions',
      (tester) async {
        await pumpPage(tester);

        expect(find.text('Sign in to manage your account.'), findsOneWidget);
        expect(find.text('Sign out'), findsNothing);
        expect(find.text('Delete account'), findsNothing);
        expect(find.text('Favorites'), findsNothing);
      },
    );

    testWidgets('PRF-2.2: the button calls its callback', (tester) async {
      await pumpPage(tester);

      await tester.tap(signInButton);

      expect(signInTaps, 1);
    });
  });

  testWidgets('PRF-4.1: switches to the guest state when the user signs out', (
    tester,
  ) async {
    final users = StreamController<User?>();
    addTearDown(users.close);
    when(repository.authStateChanges).thenAnswer((_) => users.stream);
    await pumpPage(tester);
    users.add(testUser);
    await tester.pumpAndSettle();
    expect(find.text(testUser.email!), findsOneWidget);

    users.add(null);
    await tester.pumpAndSettle();

    expect(find.text(testUser.email!), findsNothing);
    expect(signInButton, findsOneWidget);
  });

  group('sign out', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
    }

    testWidgets('PRF-4.2: cancel does not sign out', (tester) async {
      await pumpPage(tester);
      await openDialog(tester);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      verifyNever(repository.signOut);
    });

    testWidgets('PRF-4.1: confirm signs out', (tester) async {
      when(repository.signOut).thenAnswer((_) async => const Ok(null));
      await pumpPage(tester);
      await openDialog(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
      await tester.pumpAndSettle();

      verify(repository.signOut).called(1);
    });

    testWidgets('PRF-4.3: a failure shows a message', (tester) async {
      when(repository.signOut)
          .thenAnswer((_) async => const Err(Failure.network()));
      await pumpPage(tester);
      await openDialog(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
      await tester.pumpAndSettle();

      expect(
        find.text('Check your internet connection and try again.'),
        findsOneWidget,
      );
    });
  });

  group('delete account', () {
    testWidgets('PRF-5.1: warns and needs a password', (tester) async {
      await pumpPage(tester);
      await openDeleteDialog(tester);

      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(tester.widget<TextButton>(deleteButton).onPressed, isNull);

      await tester.enterText(find.byType(TextField), password);
      await tester.pump();

      expect(tester.widget<TextButton>(deleteButton).onPressed, isNotNull);
    });

    testWidgets(
      'AUTH-16.1: the delete-account password is hidden with a show button',
      (tester) async {
        await pumpPage(tester);
        await openDeleteDialog(tester);

        expect(
          tester.widget<TextField>(find.byType(TextField)).obscureText,
          isTrue,
        );
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byTooltip('Show password'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PRF-7.1: a wrong password keeps the dialog open with a message',
      (tester) async {
        when(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: password,
          ),
        ).thenAnswer(
          (_) async =>
              const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
        );
        await pumpPage(tester);
        await openDeleteDialog(tester);
        await tester.enterText(find.byType(TextField), password);
        await tester.pump();

        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        expect(find.text('Wrong email or password.'), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        verifyNever(repository.deleteAccount);
      },
    );

    testWidgets('PRF-5.2: success deletes the account and closes the dialog', (
      tester,
    ) async {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));
      await pumpPage(tester);
      await openDeleteDialog(tester);
      await tester.enterText(find.byType(TextField), password);
      await tester.pump();

      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      verify(repository.deleteAccount).called(1);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('the dialog keeps its content when deletion ends the session', (
      tester,
    ) async {
      final users = StreamController<User?>.broadcast();
      addTearDown(users.close);
      when(repository.authStateChanges).thenAnswer(
        (_) => Stream.multi((listener) {
          listener.add(testUser);
          users.stream.listen(listener.add);
        }),
      );
      final deletion = Completer<Result<void>>();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) => deletion.future);
      await pumpPage(tester);
      await openDeleteDialog(tester);
      await tester.enterText(find.byType(TextField), password);
      await tester.pump();

      await tester.tap(deleteButton);
      await tester.pump();
      // Firebase ends the session before the deletion call returns.
      users.add(null);
      await tester.pump();

      expect(find.byType(TextField), findsOneWidget);
      expect(find.textContaining('Sign in again with Google'), findsNothing);

      deletion.complete(const Ok(null));
      await tester.pumpAndSettle();
    });

    testWidgets('PRF-5.3: an account with a password and Apple is '
        'checked with Apple, not the password', (tester) async {
      when(repository.authStateChanges).thenAnswer(
        (_) => Stream<User?>.value(
          testUser.copyWith(
            signInMethods: {SignInMethod.password, SignInMethod.apple},
          ),
        ),
      );
      when(
        () => repository.reauthenticate(
          SignInMethod.apple,
          revokeAppleToken: true,
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));
      await pumpPage(tester);
      await openDeleteDialog(tester);

      expect(find.byType(TextField), findsNothing);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      verify(
        () => repository.reauthenticate(
          SignInMethod.apple,
          revokeAppleToken: true,
        ),
      ).called(1);
      verify(repository.deleteAccount).called(1);
    });

    testWidgets('PRF-5.4: where Apple is not offered, an account with a '
        'password and Apple enters the password', (tester) async {
      when(repository.authStateChanges).thenAnswer(
        (_) => Stream<User?>.value(
          testUser.copyWith(
            signInMethods: {SignInMethod.password, SignInMethod.apple},
          ),
        ),
      );
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));
      await pumpPage(tester, providers: {SignInMethod.google});
      await openDeleteDialog(tester);

      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), password);
      await tester.pump();
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      verify(repository.deleteAccount).called(1);
      verifyNever(
        () => repository.reauthenticate(
          SignInMethod.apple,
          revokeAppleToken: any(named: 'revokeAppleToken'),
        ),
      );
    });

    group('account without a password', () {
      const googleUser = User(
        id: 'user-1',
        email: 'user@example.com',
        signInMethods: {SignInMethod.google},
      );

      setUp(() {
        when(repository.authStateChanges)
            .thenAnswer((_) => Stream<User?>.value(googleUser));
      });

      testWidgets('PRF-5.5: no password field for a provider account', (
        tester,
      ) async {
        await pumpPage(tester);
        await openDeleteDialog(tester);

        expect(
          find.textContaining('Sign in again with Google'),
          findsOneWidget,
        );
        expect(find.byType(TextField), findsNothing);
        expect(tester.widget<TextButton>(deleteButton).onPressed, isNotNull);
      });

      testWidgets('PRF-5.5: a provider sign-in deletes the account', (
        tester,
      ) async {
        when(() => repository.reauthenticate(SignInMethod.google))
            .thenAnswer((_) async => const Ok(null));
        when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));
        await pumpPage(tester);
        await openDeleteDialog(tester);

        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        verify(repository.deleteAccount).called(1);
        expect(find.byType(AlertDialog), findsNothing);
      });

      testWidgets('PRF-5.6: a cancelled provider sign-in deletes nothing', (
        tester,
      ) async {
        when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
          (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
        );
        await pumpPage(tester);
        await openDeleteDialog(tester);

        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        verifyNever(repository.deleteAccount);
        expect(find.text('Something went wrong. Try again.'), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        // Still signed in: the account view stays, with its email.
        expect(find.text('user@example.com'), findsOneWidget);
        expect(find.text('Delete account'), findsOneWidget);
      });

      testWidgets('PRF-7.2: a different account shows its message', (
        tester,
      ) async {
        when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
          (_) async => const Err(Failure.auth(AuthFailureReason.userMismatch)),
        );
        await pumpPage(tester);
        await openDeleteDialog(tester);

        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'This is a different account. Sign in with the account you use '
            'in this app.',
          ),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsOneWidget);
      });
    });
  });
}
