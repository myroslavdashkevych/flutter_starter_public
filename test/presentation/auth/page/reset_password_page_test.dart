import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:flutter_starter/domain/use_case/auth/send_password_reset_use_case.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/auth/bloc/reset_password_bloc.dart';
import 'package:flutter_starter/presentation/auth/page/reset_password_page.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_submit_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/accessibility.dart';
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
          create: (_) => ResetPasswordBloc(
            SendPasswordResetUseCase(repository, FakeAnalyticsRepository()),
          ),
          child: ResetPasswordPage(onSignIn: () {}),
        ),
      );

  testAccessibility(
    (tester, theme, locale) => tester.pumpWidget(
      page(MockAuthRepository(), theme: theme, locale: locale),
    ),
  );

  testWidgets(
    'AUTH-4.3: a submit shows the form progress and disables the form',
    (tester) async {
      const email = 'user@example.com';
      final result = Completer<Result<void>>();
      final repository = MockAuthRepository();
      when(() => repository.sendPasswordReset(email: email, languageCode: 'en'))
          .thenAnswer((_) => result.future);
      await tester.pumpWidget(page(repository));
      expect(find.byType(LinearProgressIndicator), findsNothing);

      await tester.enterText(find.byType(TextField), email);
      await tester.tap(find.byType(AuthSubmitButton));
      await tester.pump();

      expectAuthFormBusy(tester, submitLabel: 'Send reset link');
      result.complete(const Err(Failure.auth(AuthFailureReason.unknown)));
      await tester.pump();

      expectAuthFormIdle(tester);
    },
  );

  testWidgets('AUTH-4.2: the keyboard action of the email field submits', (
    tester,
  ) async {
    const email = 'user@example.com';
    final repository = MockAuthRepository();
    when(() => repository.sendPasswordReset(email: email, languageCode: 'en'))
        .thenAnswer((_) async => const Ok(null));
    await tester.pumpWidget(page(repository));
    await tester.enterText(find.byType(TextField), email);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    verify(() => repository.sendPasswordReset(email: email, languageCode: 'en'))
        .called(1);
  });

  testWidgets('AUTH-1.3: the email is sent without spaces at its ends', (
    tester,
  ) async {
    const email = 'user@example.com';
    final repository = MockAuthRepository();
    when(() => repository.sendPasswordReset(email: email, languageCode: 'en'))
        .thenAnswer((_) async => const Ok(null));
    await tester.pumpWidget(page(repository));

    await tester.enterText(find.byType(TextField), ' $email ');
    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pump();

    verify(() => repository.sendPasswordReset(email: email, languageCode: 'en'))
        .called(1);
  });

  testWidgets('AUTH-15.3: the email field carries the email hint', (
    tester,
  ) async {
    await tester.pumpWidget(page(MockAuthRepository()));

    expect(autofillHints(tester), [
      [AutofillHints.email],
    ]);
    expectOneAutofillGroup();
  });

  testWidgets('AUTH-14.1: the request carries the app language', (
    tester,
  ) async {
    const email = 'user@example.com';
    final repository = MockAuthRepository();
    when(() => repository.sendPasswordReset(email: email, languageCode: 'uk'))
        .thenAnswer((_) async => const Ok(null));
    await tester.pumpWidget(page(repository, locale: const Locale('uk')));

    await tester.enterText(find.byType(TextField), email);
    await tester.tap(find.byType(AuthSubmitButton));
    await tester.pump();

    verify(() => repository.sendPasswordReset(email: email, languageCode: 'uk'))
        .called(1);
  });
}
