import 'dart:async';

import 'package:flutter_starter/app/auth/apple_credential_check.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/apple_credential_state.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/use_case/auth/check_apple_credential_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_apple_credential_revocations_use_case.dart';
import 'package:flutter_starter/l10n/gen/app_localizations_en.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helper/mock.dart';

void main() {
  late MockAuthRepository repository;
  late StreamController<void> revocations;
  late GlobalKey<ScaffoldMessengerState> messengerKey;
  late AppleCredentialState? state;
  AppLifecycleListener? listener;

  final message = AppLocalizationsEn().authAppleCredentialSignedOut;

  setUp(() {
    repository = MockAuthRepository();
    revocations = StreamController<void>.broadcast();
    messengerKey = GlobalKey<ScaffoldMessengerState>();
    state = AppleCredentialState.authorized;
    when(repository.appleCredentialState).thenAnswer((_) async => Ok(state));
    when(repository.appleCredentialRevocations)
        .thenAnswer((_) => revocations.stream);
    when(repository.signOut).thenAnswer((_) async => const Ok(null));
  });

  tearDown(() async {
    listener?.dispose();
    listener = null;
    await revocations.close();
  });

  Future<void> start(
    WidgetTester tester, {
    Set<SignInMethod> offeredProviders = const {SignInMethod.apple},
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        localizationsDelegates: appLocalizationsDelegates,
        home: const Scaffold(),
      ),
    );
    listener = checkAppleCredential(
      offeredProviders: offeredProviders,
      check: CheckAppleCredentialUseCase(repository),
      watchRevocations: WatchAppleCredentialRevocationsUseCase(repository),
      messengerKey: messengerKey,
    );
    await tester.pumpAndSettle();
  }

  Future<void> resume(WidgetTester tester) async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'AUTH-21.1, AUTH-21.2, AUTH-21.3: checks at launch, on resume and on revocation',
    (tester) async {
      await start(tester);
      verify(repository.appleCredentialState).called(1);

      await resume(tester);
      verify(repository.appleCredentialState).called(1);

      revocations.add(null);
      await tester.pumpAndSettle();
      verify(repository.appleCredentialState).called(1);
      verifyNever(repository.signOut);
    },
  );

  for (final signedOutState in [
    AppleCredentialState.revoked,
    AppleCredentialState.notFound,
  ]) {
    testWidgets(
      'AUTH-22.1, AUTH-22.2: ${signedOutState.name} signs out and shows the '
      'message',
      (tester) async {
        await start(tester);
        expect(find.text(message), findsNothing);

        state = signedOutState;
        revocations.add(null);
        await tester.pump();
        await tester.pump();

        verify(repository.signOut).called(1);
        expect(find.text(message), findsOneWidget);
      },
    );
  }

  testWidgets('AUTH-21.5: nothing is checked where Apple is not offered', (
    tester,
  ) async {
    await start(tester, offeredProviders: const {SignInMethod.google});
    await resume(tester);
    revocations.add(null);
    await tester.pumpAndSettle();

    expect(listener, isNull);
    verifyNever(repository.appleCredentialState);
    verifyNever(repository.appleCredentialRevocations);
  });

  testWidgets('AUTH-23.1: a kept session shows no message', (tester) async {
    state = AppleCredentialState.transferred;
    await start(tester);

    expect(find.text(message), findsNothing);
    verifyNever(repository.signOut);
  });

  testWidgets('AUTH-23.3: a failed check shows no message', (tester) async {
    when(repository.appleCredentialState)
        .thenAnswer((_) async => const Err(Failure.network()));
    await start(tester);

    expect(find.text(message), findsNothing);
    verifyNever(repository.signOut);
  });
}
