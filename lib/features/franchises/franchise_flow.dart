import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/franchises/pages/franchise_page.dart';
import 'package:nexplay/features/franchises/pages/game_picker_page.dart';
import 'package:nexplay/features/library/models/franchises.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// "9 jogos, a seguir Halo 2".
String franchiseSummary(Franchise franchise) {
  final count = franchise.games.length;
  final games = count == 1 ? '1 jogo' : '$count jogos';
  return switch (franchise.next) {
    null => '$games, nenhum para jogar',
    Game(status: GameStatus.jogando, :final name) => '$games, jogando $name',
    Game(:final name) => '$games, a seguir $name',
  };
}

/// Pergunta o nome e os jogos de uma franquia nova, e abre a tela dela.
Future<void> createFranchise(BuildContext context) async {
  final navigator = Navigator.of(context);
  final name = await askFranchiseName(context, title: 'Nova franquia');
  if (name == null || !context.mounted) return;
  if (!await addToFranchise(context, name)) return;
  await navigator.push(
    MaterialPageRoute<void>(builder: (_) => FranchisePage(name: name)),
  );
}

/// Abre a biblioteca para escolher os jogos que entram na franquia [name].
/// Devolve falso se a pessoa desistiu.
Future<bool> addToFranchise(BuildContext context, String name) async {
  final library = LibraryScope.read(context);
  final members = library.franchises.withKey(Franchises.keyOf(name))?.games;
  final ids = await Navigator.of(context).push(
    MaterialPageRoute<Set<String>>(
      builder: (_) => GamePickerPage(
        title: 'Adicionar a $name',
        initialQuery: name,
        exclude: {for (final game in members ?? <Game>[]) game.id},
      ),
    ),
  );
  if (ids == null) return false;
  await library.setFranchise(ids, name);
  return true;
}

Future<String?> askFranchiseName(
  BuildContext context, {
  required String title,
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(title: title, initial: initial),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (_) => _submit(),
        decoration: const InputDecoration(hintText: 'Nome da franquia'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(onPressed: _submit, child: const Text('Salvar')),
      ],
    );
  }
}
