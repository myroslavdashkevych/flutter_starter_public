import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_starter/app/app.dart';
import 'package:flutter_starter/app/config/app_config.dart';
import 'package:flutter_starter/app/config/app_info.dart';
import 'package:flutter_starter/app/config/flavor.dart';
import 'package:flutter_starter/app/di/injection.dart';
import 'package:flutter_starter/app/router/app_router.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/settings.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:flutter_starter/domain/use_case/analytics/track_character_opened_use_case.dart';
import 'package:flutter_starter/domain/use_case/analytics/track_screen_view_use_case.dart';
import 'package:flutter_starter/domain/use_case/analytics/track_search_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/delete_account_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/reload_user_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/send_email_verification_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_out_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/domain/use_case/character/get_character_detail_use_case.dart';
import 'package:flutter_starter/domain/use_case/character/get_character_page_use_case.dart';
import 'package:flutter_starter/domain/use_case/settings/load_settings_use_case.dart';
import 'package:flutter_starter/domain/use_case/settings/save_settings_use_case.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_state.dart';
import 'package:flutter_starter/presentation/character_detail/bloc/character_detail_bloc.dart';
import 'package:flutter_starter/presentation/character_list/bloc/character_list_bloc.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_bloc.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_bloc.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helper/auth_fixture.dart';
import '../helper/character_fixture.dart';
import '../helper/fake_analytics_repository.dart';
import '../helper/fake_favorite_repository.dart';
import '../helper/mock.dart';

void main() {
  late MockSettingsRepository repository;
  late SettingsBloc settingsBloc;
  late AuthBloc authBloc;
  late GoRouter router;

  setUpAll(registerFallbackValues);

  setUp(() async {
    getIt
      ..registerSingleton(const AppInfo(version: '1.2.3 (4)'))
      ..registerSingleton(
        const AppConfig(
          flavor: Flavor.dev,
          rickAndMortyApiBaseUrl: 'https://characters.invalid',
          backendBaseUrl: 'https://backend.invalid',
          characterCacheTtlMinutes: 30,
          privacyPolicyUrl: 'https://privacy.invalid',
          usageDataSharingDefault: true,
        ),
      )
      ..registerSingleton(TrackScreenViewUseCase(FakeAnalyticsRepository()));
    final characterRepository = MockCharacterRepository();
    when(() => characterRepository.getPage(page: 1))
        .thenAnswer((_) async => Ok(testPage(1, ids: [1], hasMore: false)));
    when(() => characterRepository.getById(1))
        .thenAnswer((_) async => Ok(testCharacter(1)));
    getIt
      ..registerFactory(
        () => CharacterListBloc(
          GetCharacterPageUseCase(characterRepository),
          TrackSearchUseCase(FakeAnalyticsRepository()),
        ),
      )
      ..registerFactory(
        () => CharacterDetailBloc(
          GetCharacterDetailUseCase(characterRepository),
          TrackCharacterOpenedUseCase(FakeAnalyticsRepository()),
        ),
      );
    final AuthRepository authRepository = signedInAuthRepository();
    final favoriteRepository = FakeFavoriteRepository();
    getIt.registerFactory(
      () => ProfileBloc(
        WatchAuthStateUseCase(authRepository),
        SignOutUseCase(authRepository),
        DeleteAccountUseCase(
          authRepository,
          favoriteRepository,
          FakeAnalyticsRepository(),
        ),
        SendEmailVerificationUseCase(authRepository),
        ReloadUserUseCase(authRepository),
      ),
    );
    registerFavoriteBlocs(getIt, authRepository, favoriteRepository);
    authBloc = AuthBloc(WatchAuthStateUseCase(authRepository));
    await authBloc.stream.first;
    repository = MockSettingsRepository();
    when(() => repository.save(any())).thenAnswer((_) async => const Ok(null));
    router = createAppRouter(authBloc);
  });

  tearDown(() async {
    router.dispose();
    await authBloc.close();
    await getIt.reset();
  });

  // Made inside each test, so that the bloc handles its events in the fake
  // time of the widget test. There the future of close() never completes, so
  // it is not awaited.
  SettingsBloc newSettingsBloc() {
    final bloc = SettingsBloc(
      LoadSettingsUseCase(repository),
      SaveSettingsUseCase(repository),
    );
    addTearDown(() => unawaited(bloc.close()));
    return bloc;
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    List<Locale> deviceLocales = const [Locale('en')],
  }) async {
    tester.platformDispatcher.localesTestValue = deviceLocales;
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    settingsBloc = newSettingsBloc();
    await tester.pumpWidget(App(router: router, settingsBloc: settingsBloc));
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
  }

  MaterialApp materialApp(WidgetTester tester) =>
      tester.widget(find.byType(MaterialApp));

  group('device language', () {
    testWidgets('SET-3.1: a supported language is used', (tester) async {
      await pumpApp(tester, deviceLocales: const [Locale('uk', 'UA')]);

      expect(find.text("Пошук за ім'ям"), findsOneWidget);
    });

    testWidgets('SET-3.2: an unsupported language falls back to English', (
      tester,
    ) async {
      await pumpApp(tester, deviceLocales: const [Locale('de')]);

      expect(find.text('Character 1'), findsOneWidget);
    });
  });

  testWidgets('SET-4.1: the first frame uses the saved theme and language', (
    tester,
  ) async {
    when(() => repository.load()).thenAnswer(
      (_) async => const Ok(
        Settings(
          themePreference: ThemePreference.dark,
          localePreference: LocalePreference.uk,
        ),
      ),
    );
    settingsBloc = newSettingsBloc()..add(const SettingsLoadRequested());
    await tester.pump();
    expect(settingsBloc.state.isLoaded, isTrue);

    await tester.pumpWidget(App(router: router, settingsBloc: settingsBloc));

    expect(materialApp(tester).themeMode, ThemeMode.dark);
    expect(materialApp(tester).locale, const Locale('uk'));
    await tester.pumpAndSettle();
  });

  group('settings page', () {
    testWidgets('SET-10.1: shows the app version', (tester) async {
      await pumpApp(tester);
      await openSettings(tester);

      await tester.scrollUntilVisible(find.text('1.2.3 (4)'), 100);

      expect(find.text('1.2.3 (4)'), findsOneWidget);
    });

    testWidgets(
      'SET-1.1, SET-1.2: theme follows the system by default and switches live',
      (tester) async {
        await pumpApp(tester);
        await openSettings(tester);
        expect(materialApp(tester).themeMode, ThemeMode.system);

        await tester.tap(find.text('Dark'));
        await tester.pumpAndSettle();

        expect(materialApp(tester).themeMode, ThemeMode.dark);
        verify(
          () => repository.save(
            const Settings(themePreference: ThemePreference.dark),
          ),
        ).called(1);
      },
    );

    testWidgets('SET-2.1: language switches live and back to the system', (
      tester,
    ) async {
      await pumpApp(tester);
      await openSettings(tester);

      await tester.tap(find.text('Українська'));
      await tester.pumpAndSettle();

      expect(materialApp(tester).locale, const Locale('uk'));
      expect(find.text('Налаштування'), findsWidgets);

      await tester.tap(find.text('Системна').last);
      await tester.pumpAndSettle();

      expect(materialApp(tester).locale, isNull);
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('SET-5.1: a failed save shows a message and keeps the value', (
      tester,
    ) async {
      when(() => repository.save(any()))
          .thenAnswer((_) async => const Err(Failure.cache()));
      await pumpApp(tester);
      await openSettings(tester);

      await tester.tap(find.text('Dark'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Could not save the data on this device.'),
        findsOneWidget,
      );
      expect(materialApp(tester).themeMode, ThemeMode.dark);
    });

    testWidgets(
      'SET-6.2: the usage data switch keeps its value when another user '
      'signs in',
      (tester) async {
        var stored = const Settings();
        when(() => repository.load()).thenAnswer((_) async => Ok(stored));
        when(() => repository.save(any())).thenAnswer((invocation) async {
          stored = invocation.positionalArguments.single as Settings;
          return const Ok(null);
        });
        const otherUser = User(
          id: 'user-2',
          email: 'other@example.com',
          signInMethods: {SignInMethod.password},
        );
        final authState = TestAuthState(testUser);
        addTearDown(() => unawaited(authState.close()));
        final userAuthBloc = AuthBloc(
          WatchAuthStateUseCase(authState.repository()),
        );
        addTearDown(() => unawaited(userAuthBloc.close()));
        final userRouter = createAppRouter(userAuthBloc);
        addTearDown(userRouter.dispose);
        settingsBloc = newSettingsBloc();
        await tester.pumpWidget(
          App(router: userRouter, settingsBloc: settingsBloc),
        );
        await tester.pumpAndSettle();
        expect(userAuthBloc.state, const AuthState.authenticated(testUser));
        await openSettings(tester);
        final tile = find.widgetWithText(SwitchListTile, 'Share usage data');
        await tester.scrollUntilVisible(tile, 100);
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(tile).value, isFalse);

        authState
          ..set(null)
          ..set(otherUser);
        await tester.pumpAndSettle();

        expect(userAuthBloc.state, const AuthState.authenticated(otherUser));
        expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      },
    );
  });

  group('keyboard', () {
    const mobile = TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    });

    final searchField = find.byType(EditableText, skipOffstage: false);

    bool hasFocus(WidgetTester tester, Finder field) =>
        tester.widget<EditableText>(field).focusNode.hasFocus;

    Future<void> focusField(WidgetTester tester, Finder field) async {
      await tester.showKeyboard(field);
      // The field listens for a tap outside only after it rebuilds with the
      // focus, one frame after showKeyboard.
      await tester.pump();
      expect(hasFocus(tester, field), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    }

    testWidgets('ACC-5.1: a tap outside the field hides the keyboard', (
      tester,
    ) async {
      await pumpApp(tester);
      await focusField(tester, searchField);

      await tester.tap(find.byType(AppBar));
      await tester.pumpAndSettle();

      expect(hasFocus(tester, searchField), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    }, variant: mobile);

    testWidgets('ACC-5.2: a tap on a button outside the field runs it', (
      tester,
    ) async {
      await pumpApp(tester);
      await focusField(tester, searchField);

      // A button on the same page, so no navigation moves the focus.
      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(hasFocus(tester, searchField), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    }, variant: mobile);

    testWidgets('ACC-5.3: a drag outside the field keeps the keyboard', (
      tester,
    ) async {
      await pumpApp(tester);
      await focusField(tester, searchField);

      // The app bar does not scroll, so only ACC-5 could hide the keyboard.
      await tester.drag(find.byType(AppBar), const Offset(0, 100));
      await tester.pumpAndSettle();

      expect(hasFocus(tester, searchField), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    }, variant: mobile);

    testWidgets('ACC-5.3: a drag beyond the device touch slop is not a tap', (
      tester,
    ) async {
      // 8 logical pixels, less than kTouchSlop, as on many Android devices.
      tester.view.gestureSettings = ui.GestureSettings(
        physicalTouchSlop: 8 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetGestureSettings);
      await pumpApp(tester);
      await focusField(tester, searchField);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(AppBar)),
      );
      await gesture.moveBy(const Offset(0, 12));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(hasFocus(tester, searchField), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    }, variant: mobile);

    testWidgets('ACC-5.1: a tap outside a dialog field hides the keyboard', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.byIcon(Icons.person_outlined));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Delete account'), 100);
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      final passwordField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(EditableText),
      );
      await focusField(tester, passwordField);

      await tester.tap(find.text('Delete account?'));
      await tester.pumpAndSettle();

      expect(hasFocus(tester, passwordField), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    }, variant: mobile);
  });
}
