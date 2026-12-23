import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/franchises/franchise_flow.dart';
import 'package:nexplay/features/library/models/franchises.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/game_tile.dart';

/// Os jogos de uma franquia: dá para pôr, tirar e trocar o nome dela.
class FranchisePage extends StatefulWidget {
  const FranchisePage({super.key, required this.name});

  final String name;

  @override
  State<FranchisePage> createState() => _FranchisePageState();
}

class _FranchisePageState extends State<FranchisePage> {
  /// Fica guardado para a tela não perder o nome se todos os jogos saírem.
  late String _name = widget.name;

  Future<void> _rename(Franchise franchise) async {
    final library = LibraryScope.read(context);
    final name = await askFranchiseName(
      context,
      title: 'Nome da franquia',
      initial: _name,
    );
    if (name == null || name == _name || !mounted) return;
    setState(() => _name = name);
    await library.setFranchise({for (final g in franchise.games) g.id}, name);
  }

  Future<void> _remove(Game game) async {
    final library = LibraryScope.read(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${game.name} saiu da franquia.'),
          persist: false,
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => library.setFranchise({game.id}, game.franchise),
          ),
        ),
      );
    await library.setFranchise({game.id}, '');
  }

  @override
  Widget build(BuildContext context) {
    final library = LibraryScope.of(context);
    final franchise = library.franchises.withKey(Franchises.keyOf(_name));

    return Scaffold(
      appBar: PageBar(
        title: _name,
        actions: [
          if (franchise != null)
            RoundIconButton(
              icon: Icons.edit_outlined,
              tooltip: 'Trocar o nome',
              onPressed: () => _rename(franchise),
              background: Colors.transparent,
            ),
          RoundIconButton(
            icon: Icons.add_rounded,
            tooltip: 'Adicionar jogos',
            onPressed: () => addToFranchise(context, _name),
            background: Colors.transparent,
            iconSize: 24,
          ),
        ],
      ),
      body: franchise == null
          ? const Center(
              child: SingleChildScrollView(
                child: EmptyMessage(
                  icon: Icons.collections_bookmark_outlined,
                  title: 'Nenhum jogo aqui',
                  message: 'Adicione jogos pelo botão no alto da tela. Sem nenhum, a franquia some da lista.',
                ),
              ),
            )
          : _buildGames(franchise),
    );
  }

  Widget _buildGames(Franchise franchise) {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        8,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: franchise.games.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 12),
            child: Text(franchiseSummary(franchise), style: AppText.subtitle),
          );
        }
        final game = franchise.games[index - 1];
        return GameTile(
          game: game,
          details: [game.releaseYear?.toString()],
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => GameDetailPage(gameId: game.id),
            ),
          ),
          trailing: RoundIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Tirar ${game.name} da franquia',
            onPressed: () => _remove(game),
            background: Colors.transparent,
          ),
        );
      },
    );
  }
}
