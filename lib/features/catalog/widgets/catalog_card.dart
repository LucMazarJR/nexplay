import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/catalog/widgets/catalog_preview_sheet.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// Altura do card: capa + textos, que crescem com a fonte do sistema.
double catalogCardHeight(BuildContext context) =>
    150 + 8 + MediaQuery.textScalerOf(context).scale(40);

/// Card de um jogo do RAWG, no mesmo formato da grade da biblioteca.
class CatalogCard extends StatelessWidget {
  const CatalogCard({super.key, required this.game});

  final CatalogGame game;

  @override
  Widget build(BuildContext context) {
    final inLibrary = LibraryScope.of(context)
        .contains(rawgId: game.id, name: game.name);

    return Semantics(
      button: true,
      label: inLibrary ? '${game.name}, na biblioteca' : game.name,
      onTap: () => showCatalogPreview(context, game),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => showCatalogPreview(context, game),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CoverArt(
                title: game.name,
                imageUrl: game.imageUrl,
                radius: 12,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              game.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                if (inLibrary) ...[
                  const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    inLibrary ? 'Na biblioteca' : game.genre ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
