import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/add_password_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/change_email_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/change_password_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/link_sign_in_method_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/unlink_sign_in_method_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_bloc.dart';
import 'package:flutter_starter/presentation/auth/page/sign_in_method_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/accessibility.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  late MockAuthRepository repository;

  void signedInAs(
    Set<SignInMethod> methods, {
    String? email = 'user@example.com',
  }) {
    final user = User(id: 'user-1', email: email, signInMethods: methods);
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
  }

  setUpAll(() => registerFallbackValue(SignInMethod.password));

  setUp(() {
    repository = MockAuthRepository();
    signedInAs({SignInMethod.password, SignInMethod.google});
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    ThemeData? theme,
    Set<SignInMethod> providers = const {
      SignInMethod.apple,
      SignInMethod.google,
    },
    Locale locale = const Locale('en'),
  }) async {
    final analytics = FakeAnalyticsRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider(
          create: (_) => SignInMethodBloc(
            WatchAuthStateUseCase(repository),
            LinkSignInMethodUseCase(repository, analytics),
            AddPasswordUseCase(repository, analytics),
            UnlinkSignInMethodUseCase(repository, analytics),
            ChangePasswordUseCase(repository, analytics),
            ChangeEmailUseCase(repository, analytics),
          ),
          child: SignInMethodPage(providerMethods: providers),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The action button of the tile titled [method].
  Finder actionOf(String method) => find.descendant(
    of: find.widgetWithText(ListTile, method),
    matching: find.byType(TextButton),
  );

  testAccessibility(
    (tester, theme, locale) => pumpPage(tester, theme: theme, locale: locale),
  );

  testWidgets('PRF-15.1: lists each method as linked or not, with its action', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.text('Linked'), findsNWidgets(2));
    expect(find.text('Not linked'), findsOneWidget);
    expect(
      find.descendant(of: actionOf('Password'), matching: find.text('Unlink')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: actionOf('Google'), matching: find.text('Unlink')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: actionOf('Apple'), matching: find.text('Link')),
      findsOneWidget,
    );
  });

  testWidgets('PRF-15.2: the last method has no Unlink; a missing password has '
      'Add', (tester) async {
    signedInAs({SignInMethod.google});
    await pumpPage(tester);

    expect(actionOf('Google'), findsNothing);
    expect(
      find.descendant(of: actionOf('Password'), matching: find.text('Add')),
      findsOneWidget,
    );
  });

  testWidgets('PRF-15.3: Apple is not listed where it is not offered', (
    tester,
  ) async {
    await pumpPage(tester, providers: {SignInMethod.google});

    expect(find.text('Apple'), findsNothing);
  });

  testWidgets('PRF-15.4: an account without an email has no password row', (
    tester,
  ) async {
    signedInAs({SignInMethod.apple}, email: null);
    await pumpPage(tester);

    expect(find.text('Password'), findsNothing);
  });

  testWidgets('PRF-16.1: Link asks for the password first, then links', (
    tester,
  ) async {
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
    ).thenAnswer((_) async => const Ok(null));
    when(repository.linkApple).thenAnswer((_) async => const Ok(null));
    await pumpPage(tester);

    await tester.tap(actionOf('Apple'));
    await tester.pumpAndSettle();
    expect(
      find.text("To confirm it's you, enter your password first."),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'secret1');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Continue'));
    await tester.pumpAndSettle();

    verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
      repository.linkApple,
    ]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets(
    'PRF-16.2: where Apple is not offered, an account with a password '
    'and Apple asks for the password first',
    (tester) async {
      signedInAs({SignInMethod.password, SignInMethod.apple});
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.linkGoogle).thenAnswer((_) async => const Ok(null));
      await pumpPage(tester, providers: {SignInMethod.google});

      await tester.tap(actionOf('Google'));
      await tester.pumpAndSettle();

      expect(
        find.text("To confirm it's you, enter your password first."),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'secret1');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Continue'));
      await tester.pumpAndSettle();

      verifyInOrder([
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
        repository.linkGoogle,
      ]);
    },
  );

  testWidgets('PRF-16.5: a wrong password keeps the dialog with its '
      'message', (tester) async {
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'wrong11'),
    ).thenAnswer(
      (_) async =>
          const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
    );
    await pumpPage(tester);

    await tester.tap(actionOf('Apple'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wrong11');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    verifyNever(repository.linkApple);
  });

  testWidgets('PRF-17.1: Add asks for a new password twice and names the '
      'provider check', (tester) async {
    signedInAs({SignInMethod.google});
    await pumpPage(tester);

    await tester.tap(actionOf('Password'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.textContaining('sign in again with Google'), findsOneWidget);
  });

  testWidgets('PRF-18.1: Unlink of a provider confirms and checks with it', (
    tester,
  ) async {
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));
    when(() => repository.unlink(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));
    await pumpPage(tester);

    await tester.tap(actionOf('Google'));
    await tester.pumpAndSettle();
    expect(find.text('Unlink Google?'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'Unlink'),
      ),
    );
    await tester.pumpAndSettle();

    verifyInOrder([
      () => repository.reauthenticate(SignInMethod.google),
      () => repository.unlink(SignInMethod.google),
    ]);
  });

  testWidgets('PRF-18.2: cancelling the confirmation changes nothing', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.tap(actionOf('Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    verifyNever(() => repository.reauthenticate(SignInMethod.google));
    expect(find.byType(AlertDialog), findsNothing);
  });

  group('changing methods', () {
    const passwordAndGoogle = User(
      id: 'user-1',
      email: 'user@example.com',
      signInMethods: {SignInMethod.password, SignInMethod.google},
    );
    final dialogUnlink = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, 'Unlink'),
    );

    late User current;
    late StreamController<User?> changes;

    /// Called first in each test. The Bloc subscribes first and gets
    /// [changes]; every later read (the use cases' current user) gets
    /// [current]. `.first` of `TestAuthState`'s stream does not complete in a
    /// widget test, so it is not used here.
    void useAuthState([User user = passwordAndGoogle]) {
      current = user;
      changes = StreamController<User?>()..add(user);
      // Not awaited: the done event waits for the page's listener.
      addTearDown(() => unawaited(changes.close()));
      var reads = 0;
      repository = MockAuthRepository();
      when(repository.authStateChanges).thenAnswer(
        (_) => reads++ == 0 ? changes.stream : Stream<User?>.value(current),
      );
    }

    /// The user after a change, as `userChanges` delivers it (PRF-15).
    void changeUser(User user) {
      current = user;
      changes.add(user);
    }

    /// The status line of the tile titled [method].
    Finder statusOf(String method, String status) => find.descendant(
      of: find.widgetWithText(ListTile, method),
      matching: find.text(status),
    );

    Future<void> enterPassword(WidgetTester tester, String password) async {
      await tester.enterText(find.byType(TextField), password);
      await tester.pump();
    }

    testWidgets('PRF-16.3: a linked provider is shown as linked', (
      tester,
    ) async {
      useAuthState();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.linkApple).thenAnswer((_) async {
        changeUser(
          passwordAndGoogle.copyWith(
            signInMethods: SignInMethod.values.toSet(),
          ),
        );
        return const Ok(null);
      });
      await pumpPage(tester);

      await tester.tap(actionOf('Apple'));
      await tester.pumpAndSettle();
      await enterPassword(tester, 'secret1');
      await tester.tap(find.widgetWithText(TextButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(statusOf('Apple', 'Linked'), findsOneWidget);
      expect(
        find.descendant(of: actionOf('Apple'), matching: find.text('Unlink')),
        findsOneWidget,
      );
    });

    testWidgets('PRF-18.1: unlinking the password asks for it and shows the '
        'password as not linked', (tester) async {
      useAuthState();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(() => repository.unlink(SignInMethod.password))
          .thenAnswer((_) async {
            changeUser(
              passwordAndGoogle.copyWith(signInMethods: {SignInMethod.google}),
            );
            return const Ok(null);
          });
      await pumpPage(tester);

      await tester.tap(actionOf('Password'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You will no longer sign in with your password. Enter it to '
          'confirm.',
        ),
        findsOneWidget,
      );
      await enterPassword(tester, 'secret1');
      await tester.tap(dialogUnlink);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(statusOf('Password', 'Not linked'), findsOneWidget);
      expect(
        find.descendant(of: actionOf('Password'), matching: find.text('Add')),
        findsOneWidget,
      );
      // Google is now the last method (PRF-15).
      expect(actionOf('Google'), findsNothing);
    });

    testWidgets('PRF-18.3: a wrong password keeps the method and shows '
        'its message', (tester) async {
      useAuthState();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'wrong11',
        ),
      ).thenAnswer(
        (_) async =>
            const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
      );
      await pumpPage(tester);

      await tester.tap(actionOf('Password'));
      await tester.pumpAndSettle();
      await enterPassword(tester, 'wrong11');
      await tester.tap(dialogUnlink);
      await tester.pumpAndSettle();

      expect(find.text('Wrong email or password.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      verifyNever(() => repository.unlink(any()));
    });

    testWidgets('a failure of a closed dialog does not show in the next one', (
      tester,
    ) async {
      useAuthState();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'wrong11',
        ),
      ).thenAnswer(
        (_) async =>
            const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
      );
      await pumpPage(tester);
      await tester.tap(actionOf('Password'));
      await tester.pumpAndSettle();
      await enterPassword(tester, 'wrong11');
      await tester.tap(dialogUnlink);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(actionOf('Apple'));
      await tester.pumpAndSettle();

      expect(find.text('Wrong email or password.'), findsNothing);
    });

    testWidgets('PRF-16.4: a cancelled provider sign-in closes the dialog and '
        'shows nothing', (tester) async {
      useAuthState(
        passwordAndGoogle.copyWith(signInMethods: {SignInMethod.google}),
      );
      when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
        (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
      );
      await pumpPage(tester);

      await tester.tap(actionOf('Apple'));
      await tester.pumpAndSettle();
      expect(
        find.text("To confirm it's you, sign in again with Google first."),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(statusOf('Apple', 'Not linked'), findsOneWidget);
      verifyNever(repository.linkApple);
    });

    testWidgets('PRF-17.3: a short password shows its message and sends '
        'nothing', (tester) async {
      useAuthState(
        passwordAndGoogle.copyWith(signInMethods: {SignInMethod.google}),
      );
      await pumpPage(tester);

      await tester.tap(actionOf('Password'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '12345');
      await tester.enterText(find.byType(TextField).last, '12345');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Add'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Use at least 6 characters.'), findsOneWidget);
      verifyNever(() => repository.reauthenticate(SignInMethod.google));
      verifyNever(
        () => repository.addPassword(password: any(named: 'password')),
      );
    });

    Future<void> addPassword(WidgetTester tester, String password) async {
      await tester.tap(actionOf('Password'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, password);
      await tester.enterText(find.byType(TextField).last, password);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Add'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('PRF-17.1: an added password is shown as linked', (
      tester,
    ) async {
      const googleOnly = User(
        id: 'user-1',
        email: 'user@example.com',
        signInMethods: {SignInMethod.google},
      );
      useAuthState(googleOnly);
      when(() => repository.reauthenticate(SignInMethod.google))
          .thenAnswer((_) async => const Ok(null));
      when(() => repository.addPassword(password: 'secret1'))
          .thenAnswer((_) async {
            changeUser(passwordAndGoogle);
            return const Ok(null);
          });
      await pumpPage(tester);

      await addPassword(tester, 'secret1');

      expect(find.byType(AlertDialog), findsNothing);
      expect(statusOf('Password', 'Linked'), findsOneWidget);
      expect(
        find.descendant(
          of: actionOf('Password'),
          matching: find.text('Unlink'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('PRF-17.2: a cancelled check closes the dialog, adds nothing '
        'and shows nothing', (tester) async {
      useAuthState(
        passwordAndGoogle.copyWith(signInMethods: {SignInMethod.google}),
      );
      when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
        (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
      );
      await pumpPage(tester);

      await addPassword(tester, 'secret1');

      expect(find.byType(AlertDialog), findsNothing);
      expect(statusOf('Password', 'Not linked'), findsOneWidget);
      expect(find.text('Something went wrong. Try again.'), findsNothing);
      verifyNever(
        () => repository.addPassword(password: any(named: 'password')),
      );
    });

    testWidgets('PRF-18.1: Unlink of the password needs the password first', (
      tester,
    ) async {
      useAuthState();
      await pumpPage(tester);
      await tester.tap(actionOf('Password'));
      await tester.pumpAndSettle();

      expect(tester.widget<TextButton>(dialogUnlink).onPressed, isNull);
      await enterPassword(tester, 'secret1');
      expect(tester.widget<TextButton>(dialogUnlink).onPressed, isNotNull);
    });

    testWidgets('PRF-19.1: while a request runs, the dialog buttons are '
        'disabled', (tester) async {
      useAuthState();
      final response = Completer<Result<void>>();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) => response.future);
      await pumpPage(tester);
      await tester.tap(actionOf('Password'));
      await tester.pumpAndSettle();
      await enterPassword(tester, 'secret1');

      await tester.tap(dialogUnlink);
      await tester.pump();

      expect(tester.widget<TextButton>(dialogUnlink).onPressed, isNull);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .onPressed,
        isNull,
      );
      response.complete(
        const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
      );
      await tester.pumpAndSettle();
    });
  });

  group('password and email change', () {
    final changeEmail = find.widgetWithText(ListTile, 'Change email');
    final changePassword = find.widgetWithText(ListTile, 'Change password');

    /// The dialog's confirm button labeled [label].
    Finder confirm(String label) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, label),
    );

    Finder field(String label) => find.widgetWithText(TextField, label);

    testWidgets('ACC-4.1: the change dialog does not overflow and keeps its '
        'field and button reachable in landscape at 200% text with the '
        'keyboard open', (tester) async {
      await pumpPage(tester);
      await tester.tap(changePassword);
      await tester.pumpAndSettle();

      useLandscapeWithKeyboard(tester);
      final lastField = find.byType(EditableText).last;
      await tester.showKeyboard(lastField);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(lastField);
      await tester.pumpAndSettle();
      expect(lastField.hitTestable(), findsOneWidget);
      expect(confirm('Change').hitTestable(), findsOneWidget);
    });

    testWidgets('PRF-20.1: password account sees both change entries', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(find.text('user@example.com'), findsOneWidget);
      expect(changeEmail, findsOneWidget);
      expect(changePassword, findsOneWidget);
    });

    testWidgets('PRF-20.2: provider-only account sees no change entries', (
      tester,
    ) async {
      signedInAs({SignInMethod.google});
      await pumpPage(tester);

      expect(find.text('user@example.com'), findsOneWidget);
      expect(changeEmail, findsNothing);
      expect(changePassword, findsNothing);
    });

    testWidgets('PRF-20.3: account without an email shows no email', (
      tester,
    ) async {
      signedInAs({SignInMethod.apple}, email: null);
      await pumpPage(tester);

      expect(find.text('Email'), findsNothing);
      expect(changeEmail, findsNothing);
    });

    testWidgets(
      'PRF-21.4: fields are marked for autofill and have the toggle',
      (tester) async {
        await pumpPage(tester);

        await tester.tap(changePassword);
        await tester.pumpAndSettle();

        List<String>? hintsOf(String label) =>
            tester.widget<TextField>(field(label)).autofillHints?.toList();
        expect(hintsOf('Current password'), [AutofillHints.password]);
        expect(hintsOf('New password'), [AutofillHints.newPassword]);
        expect(hintsOf('Confirm password'), [AutofillHints.newPassword]);
        expect(find.byTooltip('Show password'), findsNWidgets(3));
      },
    );

    testWidgets('PRF-21.2: an empty current password disables Change', (
      tester,
    ) async {
      await pumpPage(tester);

      await tester.tap(changePassword);
      await tester.pumpAndSettle();
      await tester.enterText(field('New password'), 'new111');
      await tester.enterText(field('Confirm password'), 'new111');
      await tester.pump();

      expect(tester.widget<TextButton>(confirm('Change')).onPressed, isNull);
      verifyNever(
        () => repository.changePassword(password: any(named: 'password')),
      );
    });

    testWidgets('PRF-21.3: an invalid new password shows its messages and '
        'sends nothing', (tester) async {
      await pumpPage(tester);

      await tester.tap(changePassword);
      await tester.pumpAndSettle();
      await tester.enterText(field('Current password'), 'old111');
      await tester.enterText(field('New password'), '12345');
      await tester.enterText(field('Confirm password'), '54321');
      await tester.tap(confirm('Change'));
      await tester.pumpAndSettle();

      expect(find.text('Use at least 6 characters.'), findsOneWidget);
      expect(find.text('Passwords do not match.'), findsOneWidget);
      verifyNever(
        () =>
            repository.reauthenticate(any(), password: any(named: 'password')),
      );
    });

    testWidgets('PRF-21.1: success closes the dialog and shows the '
        'confirmation', (tester) async {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'old111',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(() => repository.changePassword(password: 'new111'))
          .thenAnswer((_) async => const Ok(null));
      await pumpPage(tester);

      await tester.tap(changePassword);
      await tester.pumpAndSettle();
      await tester.enterText(field('Current password'), 'old111');
      await tester.enterText(field('New password'), 'new111');
      await tester.enterText(field('Confirm password'), 'new111');
      await tester.tap(confirm('Change'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text(
          'Password changed. Your other devices will be signed out within an '
          'hour.',
        ),
        findsOneWidget,
      );
      verify(() => repository.changePassword(password: 'new111')).called(1);
    });

    testWidgets('PRF-22.1, PRF-22.2: success shows the confirmation and keeps the current '
        'email', (tester) async {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(
        () => repository.sendEmailChangeLink(
          newEmail: 'new@example.com',
          languageCode: 'en',
        ),
      ).thenAnswer((_) async => const Ok(null));
      await pumpPage(tester);

      await tester.tap(changeEmail);
      await tester.pumpAndSettle();
      await tester.enterText(field('Current password'), 'secret1');
      await tester.enterText(field('New email'), 'new@example.com');
      await tester.tap(confirm('Send link'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text(
          'Open the link sent to the new address to change your email, then '
          'sign in again with that address.',
        ),
        findsOneWidget,
      );
      expect(find.text('user@example.com'), findsOneWidget);
      expect(find.text('new@example.com'), findsNothing);
    });

    testWidgets(
      'AUTH-1.3, PRF-22.1: the new email is sent without spaces at its '
      'ends',
      (tester) async {
        when(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: 'secret1',
          ),
        ).thenAnswer((_) async => const Ok(null));
        when(
          () => repository.sendEmailChangeLink(
            newEmail: 'new@example.com',
            languageCode: 'en',
          ),
        ).thenAnswer((_) async => const Ok(null));
        await pumpPage(tester);

        await tester.tap(changeEmail);
        await tester.pumpAndSettle();
        await tester.enterText(field('Current password'), 'secret1');
        await tester.enterText(field('New email'), ' new@example.com ');
        await tester.tap(confirm('Send link'));
        await tester.pumpAndSettle();

        verify(
          () => repository.sendEmailChangeLink(
            newEmail: 'new@example.com',
            languageCode: 'en',
          ),
        ).called(1);
      },
    );

    testWidgets('PRF-22.3: the current address shows its message and sends '
        'nothing', (tester) async {
      await pumpPage(tester);

      await tester.tap(changeEmail);
      await tester.pumpAndSettle();
      await tester.enterText(field('Current password'), 'secret1');
      await tester.enterText(field('New email'), 'user@example.com');
      await tester.tap(confirm('Send link'));
      await tester.pumpAndSettle();

      expect(find.text('This is your current email'), findsOneWidget);
      verifyNever(
        () =>
            repository.reauthenticate(any(), password: any(named: 'password')),
      );
    });

    testWidgets('PRF-24.2: network failure shows the message in the dialog', (
      tester,
    ) async {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(
        () => repository.sendEmailChangeLink(
          newEmail: 'new@example.com',
          languageCode: 'en',
        ),
      ).thenAnswer((_) async => const Err(Failure.network()));
      await pumpPage(tester);

      await tester.tap(changeEmail);
      await tester.pumpAndSettle();
      await tester.enterText(field('Current password'), 'secret1');
      await tester.enterText(field('New email'), 'new@example.com');
      await tester.tap(confirm('Send link'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text('Check your internet connection and try again.'),
        findsOneWidget,
      );
    });
  });
}
