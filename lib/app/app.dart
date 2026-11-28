import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/app/locale_resolution.dart';
import 'package:flutter_starter/domain/entity/settings.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/theme/app_theme.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_bloc.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_state.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  const App({
    required this.router,
    required this.settingsBloc,
    this.scaffoldMessengerKey,
    super.key,
  });

  final GoRouter router;
  final SettingsBloc settingsBloc;

  /// Lets code outside the widget tree show a snackbar (AUTH-22).
  final GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey;

  ThemeMode _themeMode(ThemePreference preference) => switch (preference) {
    ThemePreference.system => ThemeMode.system,
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
  };

  Locale? _locale(LocalePreference preference) => switch (preference) {
    LocalePreference.system => null,
    LocalePreference.en => const Locale('en'),
    LocalePreference.uk => const Locale('uk'),
  };

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: settingsBloc,
      child: BlocBuilder<SettingsBloc, SettingsState>(
        buildWhen: (previous, current) => previous.settings != current.settings,
        builder: (context, state) => MaterialApp.router(
          onGenerateTitle: (context) => context.l10n.appTitle,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _themeMode(state.settings.themePreference),
          locale: _locale(state.settings.localePreference),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeListResolutionCallback: resolveDeviceLocale,
          routerConfig: router,
          scaffoldMessengerKey: scaffoldMessengerKey,
          // Above the navigator, so the override reaches every field,
          // dialogs included (ACC-5).
          builder: (context, child) => _TapOutsideUnfocus(child: child!),
        ),
      ),
    );
  }
}

/// Unfocuses a field when a tap outside it ends, but not when the touch moves
/// like a scroll or a drag; Flutter's default keeps the focus for touch on
/// Android and iOS (ACC-5).
class _TapOutsideUnfocus extends StatefulWidget {
  const _TapOutsideUnfocus({required this._child});

  final Widget _child;

  @override
  State<_TapOutsideUnfocus> createState() => _TapOutsideUnfocusState();
}

class _TapOutsideUnfocusState extends State<_TapOutsideUnfocus> {
  PointerDownEvent? _down;

  late final Map<Type, Action<Intent>> _actions = {
    EditableTextTapOutsideIntent: CallbackAction<EditableTextTapOutsideIntent>(
      onInvoke: _handleTapDownOutside,
    ),
    EditableTextTapUpOutsideIntent:
        CallbackAction<EditableTextTapUpOutsideIntent>(
          onInvoke: _handleTapUpOutside,
        ),
  };

  Object? _handleTapDownOutside(EditableTextTapOutsideIntent intent) {
    _down = intent.pointerDownEvent;
    return null;
  }

  Object? _handleTapUpOutside(EditableTextTapUpOutsideIntent intent) {
    final down = _down;
    final up = intent.pointerUpEvent;
    if (down == null || down.pointer != up.pointer) return null;
    _down = null;
    // The slop that scrolling uses on this device, so a scroll is never a tap.
    final touchSlop =
        MediaQuery.gestureSettingsOf(context).touchSlop ?? kTouchSlop;
    if ((up.position - down.position).distance <= touchSlop) {
      intent.focusNode.unfocus();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) =>
      Actions(actions: _actions, child: widget._child);
}
