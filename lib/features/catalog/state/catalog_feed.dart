import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/features/pick/recommender.dart';

/// Com menos que isso, a fileira pede outra página ao RAWG.
const _enough = 9;

/// Lista de jogos do RAWG carregada aos poucos, uma página por vez. Só traz o
/// que ainda não está na biblioteca, sem DLCs.
///
/// Guarda o que já veio, então a fileira da aba Descobrir e a grade do "Ver
/// tudo" usam o mesmo objeto sem repetir requisições.
class CatalogFeed extends ChangeNotifier {
  CatalogFeed(this._client, this.library, this.filters, {this.taste});

  final RawgClient _client;
  final LibraryController library;
  final CatalogFilters filters;

  /// O gosto da pessoa. Com ele, cada página vem do que mais combina para o que
  /// menos combina e, sem gênero nos filtros, só dos gêneros preferidos.
  final Recommender? taste;

  List<CatalogGame> games = [];
  bool loading = false;
  bool hasMore = true;
  String? error;
  int _nextPage = 1;

  /// A mesma lista, com outros filtros.
  CatalogFeed withFilters(CatalogFilters filters) =>
      CatalogFeed(_client, library, filters, taste: taste);

  late final List<String> _favoriteGenres = [
    if (filters.genre == null)
      for (final genre in taste?.topGenres(3) ?? const <String>[])
        ?RawgMappings.genreSlugFor(genre),
  ];

  /// Carrega a próxima página. Depois de um erro, só o [retry] tenta de novo,
  /// para a rolagem não ficar repetindo a requisição.
  Future<void> loadMore() async {
    if (loading || !hasMore || error != null) return;
    loading = true;
    notifyListeners();
    final known = {for (final game in games) game.id};
    final before = games.length;
    try {
      // Quem tem muitos jogos já tem quase todos os populares, então uma página
      // pode render pouco. Tenta mais duas; se nem assim vier nada, considera
      // que a lista acabou.
      for (var i = 0; i < 3 && hasMore; i++) {
        final page = await _client.popular(
          filters,
          genreSlugs: _favoriteGenres,
          page: _nextPage,
        );
        _nextPage++;
        hasMore = page.hasMore;
        final fresh = await _client.withoutDlc(
          page.games
              .where((game) => known.add(game.id) && !_isOwned(game))
              .toList(),
        );
        games = [...games, ..._ranked(fresh)];
        if (games.length - before >= _enough) break;
      }
      if (games.length == before) hasMore = false;
    } on RawgException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> retry() {
    error = null;
    return loadMore();
  }

  /// Tira da lista o que entrou na biblioteca depois de carregar.
  void hideOwned() {
    final fresh = games.where((game) => !_isOwned(game)).toList();
    if (fresh.length == games.length) return;
    games = fresh;
    notifyListeners();
    if (games.isEmpty) loadMore();
  }

  bool _isOwned(CatalogGame game) =>
      library.contains(rawgId: game.id, name: game.name);

  List<CatalogGame> _ranked(List<CatalogGame> page) =>
      taste?.rank(
        page,
        GameTraits.ofCatalog,
        previous: games.map(GameTraits.ofCatalog).toList(),
      ) ??
      page;
}
