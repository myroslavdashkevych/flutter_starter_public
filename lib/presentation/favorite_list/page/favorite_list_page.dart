import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/character.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/theme/build_context_page_padding.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/loading_view.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/message_view.dart';
import 'package:flutter_starter/presentation/_shared/widget/tile/character_tile.dart';
import 'package:flutter_starter/presentation/favorite_list/bloc/favorite_list_bloc.dart';
import 'package:flutter_starter/presentation/favorite_list/bloc/favorite_list_state.dart';
import 'package:material_ui/material_ui.dart';

class FavoriteListPage extends StatelessWidget {
  const FavoriteListPage({
    required this.onSignIn,
    required this.onCharacterSelected,
    required this.favoriteToggleBuilder,
    super.key,
  });

  final VoidCallback onSignIn;
  final ValueChanged<int> onCharacterSelected;
  final Widget Function(Character character) favoriteToggleBuilder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.favoriteListTitle)),
      body: BlocBuilder<FavoriteListBloc, FavoriteListState>(
        builder: (context, state) {
          final characters = state.characters;
          return switch (state.authStatus) {
            FavoriteListAuthStatus.guest => MessageView(
              text: l10n.favoriteListGuestMessage,
              action: FilledButton(
                onPressed: onSignIn,
                child: Text(l10n.profileSignIn),
              ),
            ),
            FavoriteListAuthStatus.signedIn when characters != null =>
              characters.isEmpty
                  ? MessageView.empty(text: l10n.favoriteListEmpty)
                  : ListView.separated(
                      padding: context.pagePadding(),
                      itemCount: characters.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (context, index) {
                        final character = characters[index];
                        // The key keeps a toggle's state with its character
                        // when a character above it is removed.
                        return CharacterTile(
                          key: ValueKey(character.id),
                          character: character,
                          onTap: () => onCharacterSelected(character.id),
                          trailing: favoriteToggleBuilder(character),
                        );
                      },
                    ),
            _ => const LoadingView(),
          };
        },
      ),
    );
  }
}
