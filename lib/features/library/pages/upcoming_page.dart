import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/game_tile.dart';

/// Os jogos da biblioteca que ainda não saíram, aberta pelo menu lateral.
class UpcomingPage extends StatefulWidget {
  const UpcomingPage({super.key});

  @override
  State<UpcomingPage> createState() => _UpcomingPageState();
}

class _UpcomingPageState extends State<UpcomingPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = LibraryScope.of(context).upcoming;
    final query = withoutAccents(_query.trim());
    final found = [
      for (final game in all)
        if (withoutAccents(game.name).contains(query)) game,
    ];

    return Scaffold(
      appBar: const PageBar(title: 'Ainda não lançaram'),
      body: all.isEmpty
          ? const Center(
              child: SingleChildScrollView(
                child: EmptyMessage(
                  icon: Icons.event_outlined,
                  title: 'Nada para esperar',
                  message: 'Os jogos da sua biblioteca que ainda vão sair aparecem aqui.',
                ),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: found.isEmpty ? 2 : found.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return _buildHeader();
                if (found.isEmpty) {
                  return const EmptyMessage(
                    icon: Icons.search_off_rounded,
                    title: 'Nada por aqui',
                    message: 'Nenhum jogo com esse nome.',
                  );
                }
                final game = found[index - 1];
                final year = game.releaseDate?.year;
                final startsYear =
                    index == 1 || found[index - 2].releaseDate?.year != year;
                return _buildGame(game, startsYear: startsYear);
              },
            ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Ficam fora do Escolher até o dia do lançamento. Os sem data só '
          'entram quando você tocar em "Já saiu", no jogo.',
          style: AppText.subtitle,
        ),
        const SizedBox(height: 16),
        SearchField(
          hint: 'Buscar jogo',
          onChanged: (value) => setState(() => _query = value),
        ),
      ],
    );
  }

  /// O primeiro jogo de cada ano leva o ano em cima.
  Widget _buildGame(Game game, {required bool startsYear}) {
    final date = game.releaseDate;
    final tile = GameTile(
      game: game,
      details: [if (date != null) formatRelease(date), game.genre],
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GameDetailPage(gameId: game.id),
        ),
      ),
    );
    if (!startsYear) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        SectionLabel(date == null ? 'Sem data' : '${date.year}'),
        const SizedBox(height: 4),
        tile,
      ],
    );
  }
}
