import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/add_game/add_game_flow.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';

/// Mostra os detalhes de um jogo do RAWG que ainda não está na biblioteca.
Future<void> showCatalogPreview(BuildContext context, CatalogGame game) {
  final client = CatalogScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scrollController) => _CatalogPreview(
        game: game,
        details: withDetails(client, game),
        scrollController: scrollController,
      ),
    ),
  );
}

class _CatalogPreview extends StatelessWidget {
  const _CatalogPreview({
    required this.game,
    required this.details,
    required this.scrollController,
  });

  final CatalogGame game;
  final Future<CatalogGame> details;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              height: 128,
              child: CoverArt(
                title: game.name,
                imageUrl: game.imageUrl,
                radius: 14,
                monoSize: 36,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.name,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                      height: 1.15,
                    ),
                  ),
                  if (game.meta.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(game.meta, style: AppText.subtitle),
                  ],
                  if (game.platforms.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      game.platforms.join(' · '),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ],
                  if (game.playtime != null && game.playtime! > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Cerca de ${game.playtime} h para jogar',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (game.tags.isNotEmpty) ...[
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final tag in game.tags) TagPill(tag)],
          ),
        ],
        const SizedBox(height: 24),
        const SectionLabel('Sobre', trailing: RawgCredit()),
        const SizedBox(height: 10),
        FutureBuilder<CatalogGame>(
          future: details,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final description = snapshot.data?.description;
            return Text(
              description ?? 'Sem descrição disponível.',
              style: AppText.body,
            );
          },
        ),
      ],
    );
  }
}
