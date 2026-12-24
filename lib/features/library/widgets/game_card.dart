import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Altura do card na grade: capa + textos, que crescem com a fonte do sistema.
double gameCardHeight(BuildContext context) =>
    150 + 8 + MediaQuery.textScalerOf(context).scale(40);

/// Card da grade da biblioteca.
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.game, required this.onTap});

  final Game game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          '${game.name}, ${game.statusLabel}${game.hasRating ? ', nota ${formatRating(game.rating!)} de 5' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CoverArt(
                title: game.name,
                imageUrl: game.coverUrl,
                imagePath: game.coverPath,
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
            _StatusLine(game: game),
          ],
        ),
      ),
    );
  }
}

/// Status do jogo ou, se já tiver, a nota.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.game});

  final Game game;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (game.hasRating)
          const Icon(Icons.star_rounded, size: 14, color: AppColors.star)
        else
          Dot(game.status.color, size: 7),
        SizedBox(width: game.hasRating ? 3 : 6),
        Flexible(
          child: Text(
            game.hasRating ? formatRating(game.rating!) : game.statusLabel,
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
    );
  }
}
