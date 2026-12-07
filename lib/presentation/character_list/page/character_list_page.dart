import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/character.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/l10n/failure_message.dart';
import 'package:flutter_starter/presentation/_shared/theme/build_context_page_padding.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:flutter_starter/presentation/_shared/widget/snack_bar/scaffold_messenger_state_message.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_view.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/loading_view.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/message_view.dart';
import 'package:flutter_starter/presentation/_shared/widget/tile/character_tile.dart';
import 'package:flutter_starter/presentation/character_list/bloc/character_list_bloc.dart';
import 'package:flutter_starter/presentation/character_list/bloc/character_list_event.dart';
import 'package:flutter_starter/presentation/character_list/bloc/character_list_state.dart';
import 'package:material_ui/material_ui.dart';

class CharacterListPage extends StatelessWidget {
  const CharacterListPage({
    required this.onCharacterSelected,
    required this.favoriteToggleBuilder,
    super.key,
  });

  final ValueChanged<int> onCharacterSelected;
  final Widget Function(Character character) favoriteToggleBuilder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      // The search field sits between the bar and the list, so no scroll tint.
      appBar: AppBar(
        title: Text(l10n.navCharacterList),
        notificationPredicate: (_) => false,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.content,
              AppSpacing.content,
              AppSpacing.content,
              AppSpacing.inline,
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: l10n.characterListSearchHint,
                prefixIcon: const Icon(Icons.search_outlined),
              ),
              textInputAction: TextInputAction.search,
              onChanged: (query) => context.read<CharacterListBloc>().add(
                CharacterListSearchChanged(query),
              ),
            ),
          ),
          Expanded(
            child: BlocConsumer<CharacterListBloc, CharacterListState>(
              listenWhen: (previous, current) =>
                  current.refreshFailure != null &&
                  previous.refreshFailure != current.refreshFailure,
              listener: (context, state) {
                ScaffoldMessenger.of(context)
                    .showMessage(state.refreshFailure!.message(context.l10n));
              },
              builder: (context, state) => switch (state.status) {
                CharacterListStatus.loading => const LoadingView(),
                CharacterListStatus.failure => FailureView(
                  failure: state.failure!,
                  onRetry: () => context.read<CharacterListBloc>().add(
                    const CharacterListLoadRequested(),
                  ),
                ),
                CharacterListStatus.loaded => _CharacterList(
                  state: state,
                  onCharacterSelected: onCharacterSelected,
                  favoriteToggleBuilder: favoriteToggleBuilder,
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CharacterList extends StatelessWidget {
  const _CharacterList({
    required this._state,
    required this._onCharacterSelected,
    required this._favoriteToggleBuilder,
  });

  final CharacterListState _state;
  final ValueChanged<int> _onCharacterSelected;
  final Widget Function(Character character) _favoriteToggleBuilder;

  static const _loadMoreThreshold = 0.8;

  Future<void> _handleRefresh(BuildContext context) async {
    final bloc = context.read<CharacterListBloc>()
      ..add(const CharacterListRefreshRequested());
    await bloc.stream.firstWhere(
      (state) => !state.isRefreshing,
      orElse: () => bloc.state,
    );
  }

  bool _handleScroll(BuildContext context, ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.pixels >= metrics.maxScrollExtent * _loadMoreThreshold &&
        _state.hasMore &&
        !_state.isLoadingMore &&
        _state.loadMoreFailure == null) {
      context.read<CharacterListBloc>().add(
        const CharacterListNextPageRequested(),
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final hasFooter = _state.isLoadingMore || _state.loadMoreFailure != null;
    return RefreshIndicator(
      onRefresh: () => _handleRefresh(context),
      child: _state.characters.isEmpty
          ? _EmptyList(query: _state.query)
          : NotificationListener<ScrollNotification>(
              onNotification: (notification) =>
                  _handleScroll(context, notification),
              // The search field above the list keeps its top gap.
              child: ListView.separated(
                padding: context.pagePadding(top: 0),
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: _state.characters.length + (hasFooter ? 1 : 0),
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  if (index == _state.characters.length) {
                    return _ListFooter(state: _state);
                  }
                  final character = _state.characters[index];
                  // The key keeps a toggle's state with its character when the
                  // list changes.
                  return CharacterTile(
                    key: ValueKey(character.id),
                    character: character,
                    onTap: () => _onCharacterSelected(character.id),
                    trailing: _favoriteToggleBuilder(character),
                  );
                },
              ),
            ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this._query});

  final String _query;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Always scrollable, so pull-to-refresh works on an empty result too, and
    // at least as tall as its space, so the message stays centered.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: MessageView.empty(
              text: _query.trim().isEmpty
                  ? l10n.characterListEmpty
                  : l10n.characterListNoResults,
            ),
          ),
        ),
      ),
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({required this._state});

  final CharacterListState _state;

  @override
  Widget build(BuildContext context) {
    final failure = _state.loadMoreFailure;
    if (failure != null) {
      return FailureView(
        failure: failure,
        onRetry: () => context.read<CharacterListBloc>().add(
          const CharacterListNextPageRequested(),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.content),
      child: LoadingView(),
    );
  }
}
