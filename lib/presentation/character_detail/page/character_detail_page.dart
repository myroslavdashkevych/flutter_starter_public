import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/entity/character.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/l10n/character_status_label.dart';
import 'package:flutter_starter/presentation/_shared/l10n/failure_message.dart';
import 'package:flutter_starter/presentation/_shared/theme/build_context_page_padding.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_radius.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_size.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:flutter_starter/presentation/_shared/widget/image/character_image.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_view.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/loading_view.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/message_view.dart';
import 'package:flutter_starter/presentation/character_detail/bloc/character_detail_bloc.dart';
import 'package:flutter_starter/presentation/character_detail/bloc/character_detail_event.dart';
import 'package:flutter_starter/presentation/character_detail/bloc/character_detail_state.dart';
import 'package:material_ui/material_ui.dart';

class CharacterDetailPage extends StatelessWidget {
  const CharacterDetailPage({
    required this.id,
    required this.favoriteToggleBuilder,
    this.notFoundActionBuilder,
    super.key,
  });

  final int id;
  final Widget Function(Character character) favoriteToggleBuilder;

  /// When set, a missing character shows this action instead of a retry.
  final WidgetBuilder? notFoundActionBuilder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CharacterDetailBloc, CharacterDetailState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: Text(switch (state) {
            CharacterDetailLoaded(:final character) => character.name,
            _ => context.l10n.characterDetailTitle,
          }),
          actions: [
            if (state case CharacterDetailLoaded(:final character))
              favoriteToggleBuilder(character),
          ],
        ),
        body: switch (state) {
          CharacterDetailLoading() => const LoadingView(),
          CharacterDetailFailed(failure: final NotFoundFailure failure)
              when notFoundActionBuilder != null =>
            MessageView(
              text: failure.message(context.l10n),
              action: notFoundActionBuilder!(context),
            ),
          CharacterDetailFailed(:final failure) => FailureView(
            failure: failure,
            onRetry: () => context.read<CharacterDetailBloc>().add(
              CharacterDetailRetried(id),
            ),
          ),
          CharacterDetailLoaded(:final character) => _CharacterDetail(
            character: character,
          ),
        },
      ),
    );
  }
}

class _CharacterDetail extends StatelessWidget {
  const _CharacterDetail({required this._character});

  final Character _character;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fields = [
      (l10n.characterDetailStatus, _character.status.label(l10n)),
      (l10n.characterDetailSpecies, _character.species),
      (l10n.characterDetailGender, _character.gender),
      (l10n.characterDetailOrigin, _character.originName),
      (l10n.characterDetailLocation, _character.locationName),
      (l10n.characterDetailEpisodes, '${_character.episodeCount}'),
    ];
    return ListView(
      padding: context.pagePadding(),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.content,
            0,
            AppSpacing.content,
            AppSpacing.content,
          ),
          child: AspectRatio(
            aspectRatio: 1,
            child: CharacterImage(
              url: _character.imageUrl,
              borderRadius: BorderRadius.circular(AppRadius.image),
            ),
          ),
        ),
        for (final (label, value) in fields) ...[
          _CharacterField(label: label, value: value),
          const Divider(),
        ],
      ],
    );
  }
}

class _CharacterField extends StatelessWidget {
  const _CharacterField({required this._label, required this._value});

  final String _label;
  final String _value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.fieldRow),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.content,
          vertical: AppSpacing.inline,
        ),
        child: Row(
          spacing: AppSpacing.content,
          children: [
            Expanded(
              child: Text(
                _label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: Text(
                _value,
                textAlign: TextAlign.end,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
