import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';

/// Lista de jogos do RAWG carregada aos poucos, uma página por vez.
///
/// Guarda o que já veio, então a fileira da aba Buscar e a grade do "Ver tudo"
/// usam o mesmo objeto sem repetir requisições. Para outros filtros, crie
/// outro [CatalogFeed].
class CatalogFeed extends ChangeNotifier {
  CatalogFeed(this._client, this.filters);

  final RawgClient _client;
  final CatalogFilters filters;

  List<CatalogGame> games = [];
  bool loading = false;
  bool hasMore = true;
  String? error;
  int _nextPage = 1;

  /// Carrega a próxima página. Depois de um erro, só o [retry] tenta de novo,
  /// para a rolagem não ficar repetindo a requisição.
  Future<void> loadMore() async {
    if (loading || !hasMore || error != null) return;
    loading = true;
    notifyListeners();
    try {
      final known = {for (final game in games) game.id};
      var fresh = <CatalogGame>[];
      // Uma página pode vir só com jogos sem capa, que são descartados. Tenta
      // mais duas; se nem assim vier nada, considera que a lista acabou.
      for (var i = 0; i < 3 && hasMore && fresh.isEmpty; i++) {
        final page = await _client.popular(filters, page: _nextPage);
        _nextPage++;
        hasMore = page.hasMore;
        fresh = page.games.where((g) => known.add(g.id)).toList();
      }
      if (fresh.isEmpty) hasMore = false;
      games = [...games, ...fresh];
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
}
