import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/settings.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/l10n/failure_message.dart';
import 'package:flutter_starter/presentation/_shared/theme/build_context_page_padding.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:flutter_starter/presentation/_shared/widget/snack_bar/scaffold_messenger_state_message.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_bloc.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_event.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_state.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    required this.appVersion,
    required this.privacyPolicyUrl,
    required this.onOpenLink,
    this.onLogs,
    this.onTestCrash,
    super.key,
  });

  final String appVersion;
  final Uri privacyPolicyUrl;

  /// Opens a web page; returns false when it could not be opened.
  final Future<bool> Function(Uri url) onOpenLink;

  /// Opens the logs; null hides the entry.
  final VoidCallback? onLogs;

  /// Causes an error to check crash reporting; null hides the entry.
  final VoidCallback? onTestCrash;

  Future<void> _handlePrivacyPolicyTap(BuildContext context) async {
    final opened = await onOpenLink(privacyPolicyUrl);
    if (opened || !context.mounted) return;
    final l10n = context.l10n;
    ScaffoldMessenger.of(context).showMessage(
      l10n.settingsLinkOpenFailed,
      action: SnackBarAction(
        label: l10n.settingsCopyLink,
        onPressed: () =>
            Clipboard.setData(ClipboardData(text: privacyPolicyUrl.toString())),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bloc = context.read<SettingsBloc>();
    final theme = Theme.of(context);
    // A number reads in mono (label-medium), in the subtitle's color.
    final versionStyle = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: BlocConsumer<SettingsBloc, SettingsState>(
        listenWhen: (previous, current) =>
            current.saveFailure != null &&
            previous.saveFailure != current.saveFailure,
        listener: (context, state) {
          ScaffoldMessenger.of(context)
              .showMessage(state.saveFailure!.message(context.l10n));
        },
        builder: (context, state) {
          final settings = state.settings;
          return ListView(
            // The first section title has its own top gap.
            padding: context.pagePadding(top: 0),
            children: [
              _SectionTitle(l10n.settingsAppearanceSection),
              _SubsectionTitle(l10n.settingsThemeSection),
              _ChoiceGroup(
                value: settings.themePreference,
                choices: [
                  (ThemePreference.system, l10n.settingsThemeSystem),
                  (ThemePreference.light, l10n.settingsThemeLight),
                  (ThemePreference.dark, l10n.settingsThemeDark),
                ],
                onChanged: (preference) =>
                    bloc.add(SettingsThemeChanged(preference)),
              ),
              _SubsectionTitle(l10n.settingsLanguageSection),
              _ChoiceGroup(
                value: settings.localePreference,
                choices: [
                  (LocalePreference.system, l10n.settingsLanguageSystem),
                  (LocalePreference.en, l10n.settingsLanguageEnglish),
                  (LocalePreference.uk, l10n.settingsLanguageUkrainian),
                ],
                onChanged: (preference) =>
                    bloc.add(SettingsLocaleChanged(preference)),
              ),
              const Divider(),
              _SectionTitle(l10n.settingsPrivacySection),
              SwitchListTile(
                value: settings.usageDataSharing,
                onChanged: (enabled) =>
                    bloc.add(SettingsUsageDataSharingChanged(enabled)),
                title: Text(l10n.settingsShareUsageData),
                subtitle: Text(l10n.settingsShareUsageDataDescription),
              ),
              ListTile(
                title: Text(l10n.settingsPrivacyPolicy),
                onTap: () => _handlePrivacyPolicyTap(context),
              ),
              const Divider(),
              _SectionTitle(l10n.settingsAboutSection),
              ListTile(
                title: Text(l10n.settingsAppVersion),
                subtitle: Text(appVersion, style: versionStyle),
              ),
              if (onLogs != null)
                ListTile(title: Text(l10n.settingsLogs), onTap: onLogs),
              if (onTestCrash != null)
                ListTile(
                  title: Text(l10n.settingsTestCrash),
                  onTap: onTestCrash,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this._text);

  final String _text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.content,
        AppSpacing.section,
        AppSpacing.content,
        0,
      ),
      child: Text(
        _text,
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

/// One choice of several, each value shown with its label in the given order.
class _ChoiceGroup<T extends Object> extends StatelessWidget {
  const _ChoiceGroup({
    required this._value,
    required this._choices,
    required this._onChanged,
  });

  final T _value;
  final List<(T, String)> _choices;
  final ValueChanged<T> _onChanged;

  @override
  Widget build(BuildContext context) {
    return RadioGroup<T>(
      groupValue: _value,
      // A tile that is not toggleable never reports null.
      onChanged: (value) => _onChanged(value!),
      child: Column(
        children: [
          for (final (value, label) in _choices)
            RadioListTile<T>(value: value, title: Text(label)),
        ],
      ),
    );
  }
}

/// The title of a group of choices inside a section.
class _SubsectionTitle extends StatelessWidget {
  const _SubsectionTitle(this._text);

  final String _text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.content),
      child: Text(_text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
