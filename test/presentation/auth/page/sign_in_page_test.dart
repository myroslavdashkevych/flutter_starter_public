import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/provider_sign_in.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/_shared/theme/app_theme.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:flutter_starter/presentation/_shared/widget/field/password_field.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_text.dart';
import 'package:flutter_starter/presentation/auth/page/sign_in_page.dart';
import 'package:flutter_starter/presentation/auth/widget/apple_sign_in_button.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_submit_button.dart';
import 'package:flutter_starter/presentation/auth/widget/email_field.dart';
import 'package:flutter_starter/presentation/auth/widget/google_sign_in_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/accessibility.dart';
import '../../../helper/auth_fixture.dart';
import '../../../helper/auth_form.dart';
import '../../../helper/mock.dart';
import '../../../helper/platform_view.dart';

void main() {
  const email = 'user@example.com';
  const password = 'secret1';

  late MockAuthRepository repository;
  var signUpTaps = 0;
  var resetTaps = 0;
  var successes = 0;

  final submit = find.widgetWithText(FilledButton, 'Sign in');

  setUp(() {
    repository = MockAuthRepository();
    signUpTaps = 0;
    resetTaps = 0;
    successes = 0;
  });

  /// Both provider buttons by default: the Apple one is forced on, so its UI
  /// is checked although the flavors keep it off.
  Future<void> pumpPage(
    WidgetTester tester, {
    ThemeData? theme,
    Set<SignInMethod> providers = const {
      SignInMethod.apple,
      SignInMethod.google,
    },
    Locale locale = const Locale('en'),
  }) {
    mockPlatformViews(tester);
    return tester.pumpWidget(
      MaterialApp(
        // The Google button reads its brand colors from the app theme.
        theme: theme ?? AppTheme.light,
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider(
          create: (_) => signInBloc(repository),
          child: SignInPage(
            providerMethods: providers,
            onSignUp: () => signUpTaps++,
            onResetPassword: () => resetTaps++,
            onSuccess: () => successes++,
          ),
        ),
      ),
    );
  }

  Future<void> fillForm(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).first, ' $email ');
    await tester.enterText(find.byType(TextField).last, password);
  }

  /// The opacity that a provider button of [type] draws with.
  double buttonOpacity(WidgetTester tester, Type type) => tester
      .widget<Opacity>(
        find.descendant(of: find.byType(type), matching: find.byType(Opacity)),
      )
      .opacity;

  testAccessibility(
    (tester, theme, locale) => pumpPage(tester, theme: theme, locale: locale),
  );

  testWidgets('AUTH-1.1, AUTH-2.3: an empty form shows localized errors', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.tap(submit);
    await tester.pump();

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('AUTH-1.1: a malformed email shows its own error', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.enterText(find.byType(TextField).first, 'user@example');

    await tester.tap(submit);
    await tester.pump();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('AUTH-1.3: the email is sent without spaces at its ends', (
    tester,
  ) async {
    when(() => repository.signIn(email: email, password: password))
        .thenAnswer((_) async => const Ok(testUser));
    await pumpPage(tester);
    await fillForm(tester);

    await tester.tap(submit);
    await tester.pump();

    verify(() => repository.signIn(email: email, password: password)).called(1);
  });

  testWidgets(
    'AUTH-4.3: an email sign-in shows the form progress and disables the form',
    (tester) async {
      final result = Completer<Result<User>>();
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) => result.future);
      await pumpPage(tester);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await fillForm(tester);

      await tester.tap(submit);
      await tester.pump();

      expectAuthFormBusy(tester, submitLabel: 'Sign in');

      result.complete(
        const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
      );
      await tester.pump();

      expectAuthFormIdle(tester);
      // The email is trimmed.
      verify(() => repository.signIn(email: email, password: password))
          .called(1);
    },
  );

  testWidgets('AUTH-4.1, AUTH-4.2: the keyboard action moves to the next field and submits from '
      'the last', (tester) async {
    when(() => repository.signIn(email: email, password: password))
        .thenAnswer((_) async => const Ok(testUser));
    await pumpPage(tester);
    await fillForm(tester);

    await tester.showKeyboard(find.byType(TextField).first);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();

    expect(fieldHasFocus(tester, 1), isTrue);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    verify(() => repository.signIn(email: email, password: password)).called(1);
  });

  testWidgets('AUTH-15.1: fields carry email and password hints in one group', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(autofillHints(tester), [
      [AutofillHints.email],
      [AutofillHints.password],
    ]);
    expectOneAutofillGroup();
  });

  testWidgets('AUTH-15.4: an email sign-in asks to save', (tester) async {
    when(() => repository.signIn(email: email, password: password))
        .thenAnswer((_) async => const Ok(testUser));
    await pumpPage(tester);
    await fillForm(tester);

    await tester.tap(submit);
    await tester.pump();

    expect(autofillContextFinishes(tester), [true]);
    expect(successes, 1);
  });

  testWidgets(
    'AUTH-15.5: a failure or a provider sign-in does not ask to save',
    (tester) async {
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer(
            (_) async =>
                const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
          );
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Ok(ProviderSignIn(user: testUser, isNewUser: false)),
      );
      await pumpPage(tester);
      await fillForm(tester);

      await tester.tap(submit);
      await tester.pump();
      await tester.tap(find.text('Continue with Google'));
      await tester.pump();
      expect(successes, 1);

      expect(autofillContextFinishes(tester), isNot(contains(true)));
    },
  );

  testWidgets(
    'AUTH-15.5: leaving the page without signing in does not ask to save',
    (tester) async {
      await pumpPage(tester);
      await fillForm(tester);

      await tester.pumpWidget(const SizedBox());

      // The group closes the autofill context without saving.
      expect(autofillContextFinishes(tester), [false]);
    },
  );

  testWidgets('AUTH-16.1, AUTH-16.2: the toggle shows and hides the password', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(isObscured(tester, 1), isTrue);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();

    expect(isObscured(tester, 1), isFalse);
    expect(find.byTooltip('Hide password'), findsOneWidget);

    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();

    expect(isObscured(tester, 1), isTrue);
    expect(find.byTooltip('Show password'), findsOneWidget);
  });

  testWidgets('AUTH-5.1: a failure shows a localized message', (tester) async {
    when(() => repository.signIn(email: email, password: password)).thenAnswer(
      (_) async =>
          const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
    );
    await pumpPage(tester);
    await fillForm(tester);

    await tester.tap(submit);
    await tester.pump();

    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(successes, 0);
  });

  testWidgets('success calls the callback once', (tester) async {
    when(() => repository.signIn(email: email, password: password))
        .thenAnswer((_) async => const Ok(testUser));
    await pumpPage(tester);
    await fillForm(tester);

    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(successes, 1);
  });

  testWidgets('AUTH-9.1, AUTH-9.2: shows only the enabled provider buttons', (
    tester,
  ) async {
    for (final (providers, apple, google) in [
      (const {SignInMethod.apple, SignInMethod.google}, 1, 1),
      (const {SignInMethod.google}, 0, 1),
      (const {SignInMethod.apple}, 1, 0),
      (const <SignInMethod>{}, 0, 0),
    ]) {
      await pumpPage(tester, providers: providers);

      expect(find.byType(AppleSignInButton), findsNWidgets(apple));
      expect(find.byType(GoogleSignInButton), findsNWidgets(google));
    }
  });

  testWidgets(
    'without Apple, Google follows the submit button at the item gap',
    (tester) async {
      await pumpPage(tester, providers: const {SignInMethod.google});

      double gap(Type above, Type below) =>
          tester.getRect(find.byType(below)).top -
          tester.getRect(find.byType(above)).bottom;

      expect(gap(EmailField, PasswordField), AppSpacing.item);
      expect(gap(AuthSubmitButton, GoogleSignInButton), AppSpacing.item);
    },
  );

  testWidgets('Apple comes first, with the Google button size', (tester) async {
    await pumpPage(tester);

    final apple = tester.getRect(find.byType(AppleSignInButton));
    final google = tester.getRect(find.byType(GoogleSignInButton));
    expect(apple.top, lessThan(google.top));
    expect(apple.size, google.size);
  });

  testWidgets('AUTH-10.1: a provider sign-in calls the callback once', (
    tester,
  ) async {
    when(repository.signInWithGoogle).thenAnswer(
      (_) async => const Ok(ProviderSignIn(user: testUser, isNewUser: false)),
    );
    await pumpPage(tester);

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(successes, 1);
  });

  testWidgets('AUTH-4.4: a provider sign-in disables the form', (tester) async {
    final result = Completer<Result<ProviderSignIn>>();
    when(repository.signInWithApple).thenAnswer((_) => result.future);
    await pumpPage(tester);
    expect(buttonOpacity(tester, AppleSignInButton), 1);
    expect(buttonOpacity(tester, GoogleSignInButton), 1);

    await tester.tap(find.bySemanticsLabel('Continue with Apple'));
    await tester.pump();

    expectAuthFormBusy(tester, submitLabel: 'Sign in');
    expect(
      tester
          .widget<GoogleSignInButton>(find.byType(GoogleSignInButton))
          .onPressed,
      isNull,
    );
    // Both provider buttons fade the same way.
    final disabledOpacity = AppTheme.light.disabledColor.a;
    expect(buttonOpacity(tester, AppleSignInButton), disabledOpacity);
    expect(buttonOpacity(tester, GoogleSignInButton), disabledOpacity);

    result.complete(const Err(Failure.auth(AuthFailureReason.unknown)));
    await tester.pump();

    expectAuthFormIdle(tester);
    expect(buttonOpacity(tester, AppleSignInButton), 1);
    expect(buttonOpacity(tester, GoogleSignInButton), 1);
  });

  group('pending link', () {
    const pendingText =
        'This email already has an account. Sign in to it the way you did '
        'before, and Google will be linked to it.';

    setUp(() {
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Err(
          Failure.auth(AuthFailureReason.accountExistsWithDifferentCredential),
        ),
      );
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) async => const Ok(testUser));
    });

    Future<void> signInWithPassword(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField).first, email);
      await tester.enterText(find.byType(TextField).last, password);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();
    }

    testWidgets(
      'AUTH-17.1: explains that the email has an account and asks for '
      'its method',
      (tester) async {
        await pumpPage(tester);

        await tester.tap(find.text('Continue with Google'));
        await tester.pump();

        expect(find.text(pendingText), findsOneWidget);
        expect(find.byType(FailureText), findsNothing);
      },
    );

    testWidgets('AUTH-17.2: a linked sign-in is confirmed and the page '
        'succeeds', (tester) async {
      when(repository.linkPendingSignIn)
          .thenAnswer((_) async => const Ok(SignInMethod.google));
      await pumpPage(tester);
      await tester.tap(find.text('Continue with Google'));
      await tester.pump();

      await signInWithPassword(tester);

      expect(
        find.text('Google is now linked to your account.'),
        findsOneWidget,
      );
      expect(successes, 1);
    });

    testWidgets('AUTH-18.2: a sign-in that links nothing says so and still '
        'succeeds', (tester) async {
      when(repository.linkPendingSignIn)
          .thenAnswer((_) async => const Ok(null));
      await pumpPage(tester);
      await tester.tap(find.text('Continue with Google'));
      await tester.pump();

      await signInWithPassword(tester);

      expect(
        find.text('Google was not linked. You can link it in Sign-in methods.'),
        findsOneWidget,
      );
      expect(successes, 1);
    });
  });

  testWidgets('AUTH-11.1: a cancelled provider sign-in shows no message', (
    tester,
  ) async {
    when(repository.signInWithGoogle).thenAnswer(
      (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
    );
    await pumpPage(tester);

    await tester.tap(find.text('Continue with Google'));
    await tester.pump();

    expect(find.byType(FailureText), findsNothing);
    expect(successes, 0);
  });

  testWidgets('links call their callbacks', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Forgot password?'));
    await tester.tap(find.text('Create an account'));

    expect(resetTaps, 1);
    expect(signUpTaps, 1);
  });
}
