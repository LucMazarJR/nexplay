import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// A lista de Próximos: o que a pessoa separou no Descobrir, até escolher um
/// para jogar.
class UpNextList extends StatelessWidget {
  const UpNextList({super.key, required this.games, required this.onPlay});

  final List<Game> games;
  final ValueChanged<Game> onPlay;

  @override
  Widget build(BuildContext context) {
    if (games.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          child: EmptyMessage(
            icon: Icons.playlist_add_rounded,
            title: 'Nada separado ainda',
            message: 'Arraste para a direita os jogos que você quer jogar. Eles ficam aqui até você escolher um.',
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 24),
      itemCount: games.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (_, index) =>
          _UpNextTile(game: games[index], onPlay: onPlay),
    );
  }
}

class _UpNextTile extends StatelessWidget {
  const _UpNextTile({required this.game, required this.onPlay});

  final Game game;
  final ValueChanged<Game> onPlay;

  @override
  Widget build(BuildContext context) {
    final note = game.status == GameStatus.continuar ? game.notes.trim() : '';
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => GameDetailPage(gameId: game.id),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 66,
                  height: 88,
                  child: CoverArt(
                    title: game.name,
                    imageUrl: game.coverUrl,
                    imagePath: game.coverPath,
                    radius: 10,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        game.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        note.isEmpty ? game.meta : note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subtitle,
                      ),
                      if (game.stores.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          game.stores.join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.subtitle,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        RoundIconButton(
          icon: Icons.play_arrow_rounded,
          tooltip: 'Jogar ${game.name}',
          onPressed: () => onPlay(game),
          background: AppColors.accentContainer,
        ),
        RoundIconButton(
          icon: Icons.close_rounded,
          tooltip: 'Tirar ${game.name} de Próximos',
          onPressed: () => LibraryScope.read(context).setUpNext(game.id, false),
          background: Colors.transparent,
        ),
      ],
    );
  }
}
