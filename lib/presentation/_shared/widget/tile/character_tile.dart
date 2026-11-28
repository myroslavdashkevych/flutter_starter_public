import 'package:flutter_starter/domain/entity/character.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/l10n/character_status_label.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_size.dart';
import 'package:flutter_starter/presentation/_shared/widget/image/character_image.dart';
import 'package:material_ui/material_ui.dart';

class CharacterTile extends StatelessWidget {
  const CharacterTile({
    required this.character,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final Character character;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(AppSize.thumbnailRadius),
        child: SizedBox.square(
          dimension: AppSize.thumbnail,
          child: CharacterImage(url: character.imageUrl),
        ),
      ),
      title: Text(character.name),
      subtitle: Text(
        '${character.species} · ${character.status.label(context.l10n)}',
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
