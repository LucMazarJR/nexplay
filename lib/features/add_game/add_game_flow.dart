import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/add_game/pages/add_game_manual_page.dart';
import 'package:nexplay/features/add_game/pages/add_game_search_page.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';

/// Abre o fluxo de adicionar: pela busca online quando a API está
/// configurada, senão direto no formulário manual.
Future<void> openAddGame(BuildContext context) {
  final catalog = CatalogScope.of(context);
  final page = catalog.isConfigured
      ? const AddGameSearchPage()
      : const AddGameManualPage();
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));
}

/// Busca os detalhes no RAWG (descrição e desenvolvedora). Se falhar,
/// devolve o jogo como veio, sem travar o fluxo.
Future<CatalogGame> withDetails(RawgClient client, CatalogGame game) async {
  if (game.description != null) return game;
  try {
    return await client.details(game);
  } on RawgException {
    return game;
  }
}

/// Adiciona um jogo da busca online na biblioteca.
Future<Game> addCatalogGame(
  BuildContext context,
  CatalogGame catalogGame, {
  GameStatus status = GameStatus.novo,
  String? platform,
}) async {
  final client = CatalogScope.of(context);
  final library = LibraryScope.read(context);
  final full = await withDetails(client, catalogGame);
  // Dois toques em telas diferentes enquanto os detalhes carregavam.
  for (final owned in library.games) {
    if (owned.rawgId == catalogGame.id) return owned;
  }
  final game = full.toGame(status: status, platform: platform);
  await library.add(game);
  return game;
}
