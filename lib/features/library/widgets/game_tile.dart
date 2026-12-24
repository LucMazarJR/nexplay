import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/core/widgets/cover_art.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Altura da linha: a da capa ou, com a fonte do sistema grande, a do nome em
/// duas linhas com o status embaixo.
double gameTileHeight(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  final text = scaler.scale(15.5) * 1.2 * 2 + 4 + scaler.scale(14) * 1.5;
  return max(64, text) + 16;
}

/// Linha de um jogo nas listas: capa, nome, status e os [details].
class GameTile extends StatelessWidget {
  const GameTile({
    super.key,
    required this.game,
    required this.onTap,
    this.details = const [],
    this.trailing,
    this.selected,
  });

  final Game game;
  final VoidCallback onTap;

  /// Vêm depois do status. Os nulos ficam de fora.
  final List<String?> details;

  final Widget? trailing;

  /// Nas listas em que se escolhem jogos, se este está escolhido.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            selected: selected,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      height: 64,
                      child: CoverArt(
                        title: game.name,
                        imageUrl: game.coverUrl,
                        imagePath: game.coverPath,
                        radius: 8,
                        monoSize: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: _buildText()),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }

  Widget _buildText() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          game.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15.5,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Dot(game.status.color, size: 7),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                [game.statusLabel, ...details.nonNulls].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.subtitle,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
