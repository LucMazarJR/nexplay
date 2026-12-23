import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/catalog/models/catalog_filters.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';

/// Uma página de resultados; [hasMore] diz se existe a próxima.
typedef CatalogPage = ({List<CatalogGame> games, bool hasMore});

class RawgException implements Exception {
  const RawgException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Cliente da API pública do RAWG (https://rawg.io/apidocs).
///
/// A chave é passada na hora de rodar o app:
/// `flutter run --dart-define=RAWG_API_KEY=sua_chave`
class RawgClient {
  RawgClient({
    required this.apiKey,
    http.Client? httpClient,
    this.now = DateTime.now,
  }) : _httpOverride = httpClient;

  factory RawgClient.fromEnvironment() =>
      RawgClient(apiKey: const String.fromEnvironment('RAWG_API_KEY'));

  final String apiKey;

  /// Data atual, usada nos filtros por época. Os testes passam uma data fixa.
  final DateTime Function() now;

  final http.Client? _httpOverride;

  // Criado só quando a primeira requisição acontece.
  late final http.Client _http = _httpOverride ?? http.Client();

  static const _host = 'api.rawg.io';
  static const _timeout = Duration(seconds: 15);

  bool get isConfigured => apiKey.trim().isNotEmpty;

  /// Busca jogos pelo nome.
  Future<List<CatalogGame>> search(
    String query, {
    CatalogFilters filters = const CatalogFilters(),
    int pageSize = 12,
  }) async {
    final text = query.trim();
    if (text.isEmpty) return [];
    final json = await _get('/api/games', {
      'search': text,
      'search_precise': 'true',
      'page_size': '$pageSize',
      ..._filterParams(filters),
    });
    return _parseList(json);
  }

  /// Uma página dos jogos mais populares que atendem aos filtros.
  ///
  /// A ordem é por quantas pessoas adicionaram o jogo no RAWG: ordenar por
  /// data traria muito jogo desconhecido. Os que não têm capa ficam de fora.
  Future<CatalogPage> popular(
    CatalogFilters filters, {
    int page = 1,
    int pageSize = 30,
  }) async {
    final json = await _get('/api/games', {
      'ordering': '-added',
      'page_size': '$pageSize',
      'page': '$page',
      ..._filterParams(filters),
    });
    return (
      games: _parseList(json).where((g) => g.imageUrl != null).toList(),
      hasMore: json['next'] != null,
    );
  }

  Map<String, String> _filterParams(CatalogFilters filters) {
    final platformId = RawgMappings.platformIds[filters.platform];
    final genre = filters.genre;
    final genreSlug = genre == null ? null : RawgMappings.genreSlugFor(genre);
    return {
      'parent_platforms': ?platformId,
      'genres': ?genreSlug,
      'dates': ?filters.period?.dates(now()),
    };
  }

  /// Lista jogos com filtros (usado no Descobrir e na Busca).
  Future<List<CatalogGame>> browse({
    List<String> genreSlugs = const [],
    List<String> tagSlugs = const [],
    String? platformFamily,
    String? search,
    String ordering = '-added',
    bool onlyWellRated = true,
    int pageSize = 20,
    int page = 1,
  }) async {
    final params = <String, String>{
      'ordering': ordering,
      'page_size': '$pageSize',
      'page': '$page',
      if (genreSlugs.isNotEmpty) 'genres': genreSlugs.join(','),
      if (tagSlugs.isNotEmpty) 'tags': tagSlugs.join(','),
      if (platformFamily != null &&
          RawgMappings.platformIds[platformFamily] != null)
        'parent_platforms': RawgMappings.platformIds[platformFamily]!,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (onlyWellRated) 'metacritic': '70,100',
    };
    final json = await _get('/api/games', params);
    return _parseList(json);
  }

  /// Completa o jogo com descrição e desenvolvedora.
  Future<CatalogGame> details(CatalogGame game) async {
    final json = await _get('/api/games/${game.id}', const {});
    final developers = (json['developers'] as List?) ?? const [];
    final developer = developers.isEmpty
        ? null
        : (developers.first as Map)['name'] as String?;
    final description = (json['description_raw'] as String?)?.trim();
    return game.withDetails(
      description: (description == null || description.isEmpty)
          ? null
          : description,
      developer: developer,
    );
  }

  void dispose() => _httpOverride?.close();

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> params,
  ) async {
    if (!isConfigured) {
      throw const RawgException(
        'Busca online desativada: falta a chave da API do RAWG.',
      );
    }
    final uri = Uri.https(_host, path, {...params, 'key': apiKey});
    try {
      final response = await _http.get(uri).timeout(_timeout);
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const RawgException(
          'A chave da API do RAWG foi recusada. Confira se ela está certa.',
        );
      }
      if (response.statusCode == 404) {
        throw const RawgException('Jogo não encontrado no RAWG.');
      }
      if (response.statusCode != 200) {
        throw RawgException(
          'O RAWG respondeu com erro (${response.statusCode}). Tente de novo.',
        );
      }
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on TimeoutException {
      throw const RawgException(
        'O RAWG demorou demais para responder. Tente de novo.',
      );
    } on SocketException {
      throw const RawgException('Sem conexão com a internet.');
    } on TlsException {
      // Comum em Wi-Fi que pede login antes de liberar a internet.
      throw const RawgException(
        'Não foi possível falar com o RAWG. Verifique sua conexão.',
      );
    } on http.ClientException {
      throw const RawgException(
        'Não foi possível falar com o RAWG. Verifique sua conexão.',
      );
    } on FormatException {
      throw const RawgException('Resposta inesperada do RAWG.');
    }
  }

  List<CatalogGame> _parseList(Map<String, dynamic> json) {
    final results = (json['results'] as List?) ?? const [];
    return results.whereType<Map<String, dynamic>>().map(parseGame).toList();
  }

  /// Converte um item da resposta do RAWG em [CatalogGame].
  static CatalogGame parseGame(Map<String, dynamic> json) {
    List<String> slugs(String key, {String? inner}) {
      final list = (json[key] as List?) ?? const [];
      return list
          .whereType<Map>()
          .map(
            (e) => (inner == null ? e : e[inner] as Map?)?['slug'] as String?,
          )
          .whereType<String>()
          .toList();
    }

    final genreSlugs = slugs('genres');
    final mainGenreSlug = genreSlugs.firstWhere(
      (s) => s != 'indie' && RawgMappings.genres.containsKey(s),
      orElse: () => genreSlugs.isEmpty ? '' : genreSlugs.first,
    );

    final tags = <String>{
      if (genreSlugs.contains('indie')) 'Indie',
      for (final slug in slugs('tags'))
        if (RawgMappings.tags[slug] != null) RawgMappings.tags[slug]!,
    }.take(6).toList();

    final released = json['released'] as String?;
    final year = released != null && released.length >= 4
        ? int.tryParse(released.substring(0, 4))
        : null;

    return CatalogGame(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?)?.trim() ?? 'Sem nome',
      year: year,
      genre: RawgMappings.genres[mainGenreSlug],
      genreSlugs: genreSlugs,
      platforms: RawgMappings.platformFamilies(
        slugs('parent_platforms', inner: 'platform'),
        slugs('platforms', inner: 'platform'),
      ),
      tags: tags,
      imageUrl: _smallCover(json['background_image']),
      playtime: (json['playtime'] as num?)?.toInt(),
      rating: (json['rating'] as num?)?.toDouble(),
    );
  }

  /// O RAWG manda a imagem em tamanho cheio; pede a versão de 640 px.
  /// Uma URL já reduzida não tem esse trecho, então fica como está.
  static String? _smallCover(Object? url) {
    if (url is! String || url.isEmpty) return null;
    return url.replaceFirst('/media/games/', '/media/resize/640/-/games/');
  }
}

/// Deixa o [RawgClient] disponível para as telas.
class CatalogScope extends InheritedWidget {
  const CatalogScope({super.key, required this.client, required super.child});

  final RawgClient client;

  static RawgClient of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CatalogScope>()!.client;

  @override
  bool updateShouldNotify(CatalogScope oldWidget) => client != oldWidget.client;
}
