import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_up_use_case.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_up_bloc.dart';
import 'package:flutter_starter/presentation/auth/page/sign_up_page.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_submit_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/accessibility.dart';
import '../../../helper/auth_fixture.dart';
import '../../../helper/auth_form.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  Widget page(AuthRepository repository, {ThemeData? theme, Locale? locale}) =>
      MaterialApp(
        theme: theme,
        locale: locale ?? const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider(
          create: (_) =>
              SignUpBloc(SignUpUseCase(repository, FakeAnalyticsRepository())),
          child: SignUpPage(onSignIn: () {}, onSuccess: () {}),
        ),
      );

  testAccessibility(
    (tester, theme, locale) => tester.pumpWidget(
      page(MockAuthRepository(), theme: theme, locale: locale),
    ),
  );

  const email = 'user@example.com';
  const password = 'secret1';

  void answerSignUp(
    MockAuthRepository repository,
    Future<Result<User>> Function() answer,
  ) => when(
    () =>
        repository.signUp(email: email, password: password, languageCode: 'en'),
  ).thenAnswer((_) => answer());

  Future<void> submitForm(WidgetTester tester) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), email);
    await tester.enterText(fields.at(1), password);
    await tester.enterText(fields.at(2), password);
    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pump();
  }

  testWidgets('AUTH-1.2: an email over 254 characters shows its message and '
      'sends nothing', (tester) async {
    final repository = MockAuthRepository();
    await tester.pumpWidget(page(repository));
    final fields = find.byType(TextField);
    // `@example.com` is 12 characters.
    await tester.enterText(fields.at(0), '${'a' * 243}@example.com');
    await tester.enterText(fields.at(1), password);
    await tester.enterText(fields.at(2), password);

    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pump();

    expect(find.text('Use at most 254 characters.'), findsOneWidget);
    verifyNever(
      () => repository.signUp(
        email: any(named: 'email'),
        password: any(named: 'password'),
        languageCode: any(named: 'languageCode'),
      ),
    );
  });

  testWidgets('AUTH-1.3: the email is sent without spaces at its ends', (
    tester,
  ) async {
    final repository = MockAuthRepository();
    answerSignUp(repository, () async => const Ok(testUser));
    await tester.pumpWidget(page(repository));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), ' $email ');
    await tester.enterText(fields.at(1), password);
    await tester.enterText(fields.at(2), password);

    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pump();

    verify(
      () => repository.signUp(
        email: email,
        password: password,
        languageCode: 'en',
      ),
    ).called(1);
  });

  testWidgets('AUTH-4.1, AUTH-4.2: the keyboard action moves to the next field and submits from '
      'the last', (tester) async {
    final repository = MockAuthRepository();
    answerSignUp(repository, () async => const Ok(testUser));
    await tester.pumpWidget(page(repository));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), email);
    await tester.enterText(fields.at(1), password);
    await tester.enterText(fields.at(2), password);

    await tester.showKeyboard(fields.at(0));
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(fieldHasFocus(tester, 1), isTrue);

    // The show-password button of the field is skipped.
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(fieldHasFocus(tester, 2), isTrue);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    verify(
      () => repository.signUp(
        email: email,
        password: password,
        languageCode: 'en',
      ),
    ).called(1);
  });

  testWidgets(
    'AUTH-4.3: a submit shows the form progress and disables the form',
    (tester) async {
      final result = Completer<Result<User>>();
      final repository = MockAuthRepository();
      answerSignUp(repository, () => result.future);
      await tester.pumpWidget(page(repository));
      expect(find.byType(LinearProgressIndicator), findsNothing);

      await submitForm(tester);

      expectAuthFormBusy(tester, submitLabel: 'Create account');
      result.complete(
        const Err(Failure.auth(AuthFailureReason.emailAlreadyInUse)),
      );
      await tester.pump();

      expectAuthFormIdle(tester);
    },
  );

  testWidgets(
    'AUTH-15.2: fields carry email and new password hints in one group',
    (tester) async {
      await tester.pumpWidget(page(MockAuthRepository()));

      expect(autofillHints(tester), [
        [AutofillHints.email],
        [AutofillHints.newPassword],
        [AutofillHints.newPassword],
      ]);
      expectOneAutofillGroup();
    },
  );

  testWidgets('AUTH-15.4: a sign-up asks to save', (tester) async {
    final repository = MockAuthRepository();
    answerSignUp(repository, () async => const Ok(testUser));
    await tester.pumpWidget(page(repository));

    await submitForm(tester);

    expect(autofillContextFinishes(tester), [true]);
  });

  testWidgets('AUTH-15.5: a failure does not ask to save', (tester) async {
    final repository = MockAuthRepository();
    answerSignUp(
      repository,
      () async => const Err(Failure.auth(AuthFailureReason.emailAlreadyInUse)),
    );
    await tester.pumpWidget(page(repository));

    await submitForm(tester);
    await tester.pumpWidget(const SizedBox());

    expect(autofillContextFinishes(tester), isNot(contains(true)));
  });

  testWidgets('AUTH-16.3: showing the password keeps the confirmation hidden', (
    tester,
  ) async {
    await tester.pumpWidget(page(MockAuthRepository()));

    await tester.tap(find.byTooltip('Show password').first);
    await tester.pump();

    expect(isObscured(tester, 1), isFalse);
    expect(isObscured(tester, 2), isTrue);
    expect(find.byTooltip('Hide password'), findsOneWidget);
    expect(find.byTooltip('Show password'), findsOneWidget);
  });

  testWidgets('AUTH-14.4: the request carries the app language', (
    tester,
  ) async {
    final repository = MockAuthRepository();
    when(
      () => repository.signUp(
        email: email,
        password: password,
        languageCode: 'uk',
      ),
    ).thenAnswer((_) async => const Ok(testUser));
    await tester.pumpWidget(page(repository, locale: const Locale('uk')));

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), email);
    await tester.enterText(fields.at(1), password);
    await tester.enterText(fields.at(2), password);
    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pump();

    verify(
      () => repository.signUp(
        email: email,
        password: password,
        languageCode: 'uk',
      ),
    ).called(1);
  });
}
