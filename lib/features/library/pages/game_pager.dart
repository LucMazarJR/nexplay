import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/pages/game_detail.dart';

/// Os detalhes de um jogo, com os vizinhos da lista ao arrastar para o lado.
class GamePager extends StatefulWidget {
  const GamePager({
    super.key,
    required this.gameIds,
    required this.initialId,
    required this.onChanged,
  });

  /// A lista como estava ao abrir. Fica parada enquanto a tela está aberta:
  /// mudar o status ou a nota não pode trocar o próximo jogo de lugar.
  final List<String> gameIds;
  final String initialId;

  /// Avisa qual jogo está na tela a cada troca.
  final ValueChanged<String> onChanged;

  @override
  State<GamePager> createState() => _GamePagerState();
}

class _GamePagerState extends State<GamePager> {
  late final _controller = PageController(
    initialPage: widget.gameIds.indexOf(widget.initialId),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _controller,
    itemCount: widget.gameIds.length,
    onPageChanged: (index) {
      // Fecha o teclado das anotações do jogo que saiu da tela.
      FocusManager.instance.primaryFocus?.unfocus();
      widget.onChanged(widget.gameIds[index]);
    },
    itemBuilder: (_, index) => GameDetailPage(
      key: ValueKey(widget.gameIds[index]),
      gameId: widget.gameIds[index],
    ),
  );
}
