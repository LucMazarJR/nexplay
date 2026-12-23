import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/library/widgets/game_tile.dart';

/// Escolhe jogos da biblioteca e devolve os ids deles.
class GamePickerPage extends StatefulWidget {
  const GamePickerPage({
    super.key,
    required this.title,
    this.initialQuery = '',
    this.exclude = const {},
  });

  final String title;

  /// Busca que já vem feita, se achar algum jogo.
  final String initialQuery;

  /// Ids que não aparecem.
  final Set<String> exclude;

  @override
  State<GamePickerPage> createState() => _GamePickerPageState();
}

class _GamePickerPageState extends State<GamePickerPage> {
  /// Em ordem alfabética, com o nome já sem acentos para a busca.
  late final List<(String, Game)> _games;
  late String _query;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _games = [
      for (final game in LibraryScope.read(context).games)
        if (!widget.exclude.contains(game.id))
          (withoutAccents(game.name), game),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    _query = widget.initialQuery;
    if (_found().isEmpty) _query = '';
  }

  List<Game> _found() {
    final query = withoutAccents(_query.trim());
    return [
      for (final (name, game) in _games)
        if (name.contains(query)) game,
    ];
  }

  void _toggle(String id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final franchises = LibraryScope.of(context).franchises;
    final found = _found();
    final count = _selected.length;

    return Scaffold(
      appBar: PageBar(title: widget.title),
      bottomNavigationBar: BottomAction(
        child: FilledButton(
          onPressed: count == 0
              ? null
              : () => Navigator.of(context).pop(_selected),
          child: Text(switch (count) {
            0 => 'Escolha os jogos',
            1 => 'Adicionar 1 jogo',
            _ => 'Adicionar $count jogos',
          }),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: SearchField(
              hint: 'Buscar na biblioteca',
              initial: _query,
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: found.isEmpty
                ? const SingleChildScrollView(
                    child: EmptyMessage(
                      icon: Icons.search_off_rounded,
                      title: 'Nada por aqui',
                      message: 'Nenhum outro jogo da biblioteca com esse nome.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    itemCount: found.length,
                    itemBuilder: (_, index) {
                      final game = found[index];
                      final selected = _selected.contains(game.id);
                      return GameTile(
                        game: game,
                        details: [
                          game.releaseYear?.toString(),
                          franchises.of(game)?.name,
                        ],
                        selected: selected,
                        onTap: () => _toggle(game.id),
                        trailing: Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: selected
                              ? AppColors.accent
                              : AppColors.borderDashed,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
