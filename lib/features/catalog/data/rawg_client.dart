import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/catalog/data/response_cache.dart';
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
    this.cache,
    this.now = DateTime.now,
  }) : _httpOverride = httpClient;

  factory RawgClient.fromEnvironment({ResponseCache? cache}) => RawgClient(
    apiKey: const String.fromEnvironment('RAWG_API_KEY'),
    cache: cache,
  );

  final String apiKey;

  /// Data atual, usada nos filtros por época. Os testes passam uma data fixa.
  final DateTime Function() now;

  /// O plano grátis do RAWG tem um limite de pedidos por mês, então as
  /// respostas ficam guardadas por alguns dias.
  final ResponseCache? cache;

  final http.Client? _httpOverride;

  // Criado só quando a primeira requisição acontece.
  late final http.Client _http = _httpOverride ?? http.Client();

  static const _host = 'api.rawg.io';
  static const _timeout = Duration(seconds: 15);

  // Por quanto tempo cada tipo de resposta vale. A lista de populares muda
  // devagar, e os detalhes de um jogo quase nunca.
  static const _keepLists = Duration(days: 3);
  static const _keepSearches = Duration(days: 7);
  static const _keepDetails = Duration(days: 30);

  bool get isConfigured => apiKey.trim().isNotEmpty;

  /// Busca jogos pelo nome.
  Future<List<CatalogGame>> search(
    String query, {
    CatalogFilters filters = const CatalogFilters(),
    int pageSize = 12,
  }) async {
    final text = query.trim();
    if (text.isEmpty) return [];
    final json = await _get(
      '/api/games',
      {
        'search': text,
        'search_precise': 'true',
        'page_size': '$pageSize',
        ..._filterParams(filters),
      },
      keep: _keepSearches,
      period: filters.period,
    );
    return _parseList(json);
  }

  /// Uma página dos jogos mais populares que atendem aos filtros.
  ///
  /// A ordem é por quantas pessoas adicionaram o jogo no RAWG: ordenar por
  /// data traria muito jogo desconhecido. Os que não têm capa ficam de fora.
  ///
  /// [genreSlugs] serve para recomendar: traz jogos de qualquer um desses
  /// gêneros, só os bem avaliados. O gênero dos filtros vale mais que ele.
  Future<CatalogPage> popular(
    CatalogFilters filters, {
    List<String> genreSlugs = const [],
    int page = 1,
  }) async {
    final recommending = genreSlugs.isNotEmpty && filters.genre == null;
    final json = await _get(
      '/api/games',
      {
        'ordering': '-added',
        // O máximo do RAWG: menos pedidos para os mesmos jogos.
        'page_size': '40',
        'page': '$page',
        if (recommending) ...{
          'genres': genreSlugs.join(','),
          'metacritic': '70,100',
        },
        ..._filterParams(filters),
      },
      keep: _keepLists,
      period: filters.period,
    );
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

  /// Completa o jogo com descrição e desenvolvedora.
  Future<CatalogGame> details(CatalogGame game) async {
    final json = await _details(game);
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

  Future<Map<String, dynamic>> _details(CatalogGame game) =>
      _get('/api/games/${game.id}', const {}, keep: _keepDetails);

  // "Jogo: Complemento" ou "Jogo - Complemento", sem horas de jogo no RAWG.
  static final _dlcName = RegExp(r'(: | [-–|] )');
  static final _remakeName = RegExp(r'remake|remaster|\(\d{4}\)');
  static final _dlcText = RegExp(r'\b(dlc|expansion|add-?on|season pass)\b');

  /// Tira da lista as DLCs e expansões.
  ///
  /// A lista do RAWG não diz o que é DLC, e o filtro dele (exclude_additions)
  /// some também com remakes e edições completas. Por isso, só quem tem cara
  /// de DLC pelo nome gasta mais um pedido, para olhar a ficha do jogo.
  Future<List<CatalogGame>> withoutDlc(List<CatalogGame> games) async {
    final dlc = await Future.wait(games.map(_isDlc));
    return [
      for (final (i, game) in games.indexed)
        if (!dlc[i]) game,
    ];
  }

  Future<bool> _isDlc(CatalogGame game) async {
    final suspect =
        (game.playtime ?? 0) == 0 &&
        _dlcName.hasMatch(game.name) &&
        !_remakeName.hasMatch(game.name.toLowerCase());
    if (!suspect) return false;
    try {
      final json = await _details(game);
      final text = (json['description_raw'] as String? ?? '').toLowerCase();
      // parents_count: de quantos jogos ele é complemento.
      return (json['parents_count'] as num? ?? 0) > 0 ||
          _dlcText.hasMatch(text);
    } on RawgException {
      // Na dúvida, mostra.
      return false;
    }
  }

  void dispose() => _httpOverride?.close();

  /// Pega a resposta do cache, se ela ainda vale, ou da internet.
  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> params, {
    required Duration keep,
    ReleasePeriod? period,
  }) async {
    if (!isConfigured) {
      throw const RawgException(
        'Busca online desativada: falta a chave da API do RAWG.',
      );
    }
    // O intervalo de datas anda todo dia; o nome da época, não.
    final key = '$path ${{...params, 'dates': ?period?.name}}';
    final saved = await cache?.read(key);
    if (saved != null && now().difference(saved.savedAt) < keep) {
      return _decode(saved.body);
    }
    try {
      final body = await _fetch(
        Uri.https(_host, path, {...params, 'key': apiKey}),
      );
      final json = _decode(body);
      await cache?.write(key, body);
      return json;
    } on RawgException {
      // Sem internet ou sem cota, a resposta vencida é melhor que nada.
      if (saved == null) rethrow;
      return _decode(saved.body);
    }
  }

  static Map<String, dynamic> _decode(String body) {
    try {
      return jsonDecode(body) as Map<String, dynamic>;
    } on FormatException {
      throw const RawgException('Resposta inesperada do RAWG.');
    }
  }

  Future<String> _fetch(Uri uri) async {
    try {
      final response = await _http.get(uri).timeout(_timeout);
      // Ao passar da cota do mês, o RAWG responde 401, como se a chave
      // estivesse errada. Só o texto diz que é o limite.
      if (response.statusCode == 429 ||
          (response.statusCode == 401 && response.body.contains('limit'))) {
        throw const RawgException(
          'O limite de consultas do RAWG acabou por agora. O que já foi '
          'carregado continua aparecendo.',
        );
      }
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
      return utf8.decode(response.bodyBytes);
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

    final tagSlugs = slugs('tags').toSet();
    final tags = <String>{
      for (final MapEntry(key: slug, value: tag) in RawgMappings.tags.entries)
        if (tagSlugs.contains(slug)) tag,
      if (genreSlugs.contains('indie')) 'Indie',
    }.take(8).toList();

    final released = DateTime.tryParse(json['released'] as String? ?? '');

    return CatalogGame(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?)?.trim() ?? 'Sem nome',
      year: released?.year,
      releaseDate: released,
      comingSoon: released == null && json['tba'] == true,
      genre: RawgMappings.genres[mainGenreSlug],
      genreSlugs: genreSlugs,
      platforms: RawgMappings.platformFamilies(
        slugs('parent_platforms', inner: 'platform'),
        slugs('platforms', inner: 'platform'),
      ),
      tags: tags,
      imageUrl: _cover(json['background_image']),
      playtime: (json['playtime'] as num?)?.toInt(),
      rating: (json['rating'] as num?)?.toDouble(),
    );
  }

  static String? _cover(Object? url) =>
      url is String && url.isNotEmpty ? url : null;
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
