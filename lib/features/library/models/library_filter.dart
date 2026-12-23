import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/game.dart';

enum LibrarySort {
  recentes('Mais recentes'),
  nome('Nome (A a Z)'),
  nota('Maior nota');

  const LibrarySort(this.label);

  final String label;
}

/// Filtros escolhidos na Biblioteca. Dentro de um grupo as opções somam
/// (PC ou Switch); entre grupos elas restringem (PC e RPG).
@immutable
class LibraryFilter {
  const LibraryFilter({
    this.platforms = const {},
    this.genres = const {},
    this.tags = const {},
    this.stores = const {},
    this.owned,
    this.fromRawg,
    this.endless = false,
  });

  final Set<String> platforms;

  /// Aqui `null` é a opção "Sem gênero".
  final Set<String?> genres;

  final Set<String> tags;
  final Set<String> stores;

  /// Verdadeiro: só o que a pessoa já tem. Falso: só o que falta conseguir.
  final bool? owned;

  /// Falso: só os jogos sem ligação com o RAWG, preenchidos à mão.
  final bool? fromRawg;

  /// Só os jogos sem fim.
  final bool endless;

  int get count =>
      platforms.length +
      genres.length +
      tags.length +
      stores.length +
      (owned == null ? 0 : 1) +
      (fromRawg == null ? 0 : 1) +
      (endless ? 1 : 0);
  bool get isEmpty => count == 0;

  bool matches(Game game) =>
      (platforms.isEmpty || platformsOf(game).any(platforms.contains)) &&
      (genres.isEmpty || genres.contains(game.genre)) &&
      (tags.isEmpty || game.tags.any(tags.contains)) &&
      (stores.isEmpty || game.stores.any(stores.contains)) &&
      (owned == null || game.owned == owned) &&
      (fromRawg == null || (game.rawgId != null) == fromRawg) &&
      (!endless || game.endless);

  /// Plataformas que valem para o filtro: a escolhida pela pessoa ou, sem
  /// ela, todas em que o jogo existe.
  static List<String> platformsOf(Game game) {
    final chosen = game.platform;
    return chosen == null ? game.platforms : [chosen];
  }

  LibraryFilter _copyWith({
    Set<String>? platforms,
    Set<String?>? genres,
    Set<String>? tags,
    Set<String>? stores,
    bool? endless,
  }) => LibraryFilter(
    platforms: platforms ?? this.platforms,
    genres: genres ?? this.genres,
    tags: tags ?? this.tags,
    stores: stores ?? this.stores,
    owned: owned,
    fromRawg: fromRawg,
    endless: endless ?? this.endless,
  );

  LibraryFilter togglePlatform(String value) =>
      _copyWith(platforms: _toggle(platforms, value));

  LibraryFilter toggleGenre(String? value) =>
      _copyWith(genres: _toggle(genres, value));

  LibraryFilter toggleTag(String value) =>
      _copyWith(tags: _toggle(tags, value));

  LibraryFilter toggleStore(String value) =>
      _copyWith(stores: _toggle(stores, value));

  LibraryFilter withEndless(bool value) => _copyWith(endless: value);

  // Nestes dois, nulo também é uma escolha ("Tanto faz").
  LibraryFilter withOwned(bool? value) => LibraryFilter(
    platforms: platforms,
    genres: genres,
    tags: tags,
    stores: stores,
    owned: value,
    fromRawg: fromRawg,
    endless: endless,
  );

  LibraryFilter withFromRawg(bool? value) => LibraryFilter(
    platforms: platforms,
    genres: genres,
    tags: tags,
    stores: stores,
    owned: owned,
    fromRawg: value,
    endless: endless,
  );

  static Set<T> _toggle<T>(Set<T> values, T value) =>
      values.contains(value) ? values.difference({value}) : {...values, value};

  /// Tira o que não existe mais na biblioteca (ex.: a última tag "Curto" foi
  /// apagada), para não sobrar um filtro que esconde tudo.
  LibraryFilter keepOnly(LibraryFilterOptions options) => _copyWith(
    platforms: platforms.where(options.platforms.containsKey).toSet(),
    genres: genres.where(options.genres.containsKey).toSet(),
    tags: tags.where(options.tags.containsKey).toSet(),
    stores: stores.where(options.stores.containsKey).toSet(),
    endless: endless && options.endless > 0,
  );

  Map<String, dynamic> toJson() => {
    'platforms': platforms.toList(),
    'genres': genres.toList(),
    'tags': tags.toList(),
    'stores': stores.toList(),
    'owned': owned,
    'fromRawg': fromRawg,
    'endless': endless,
  };

  factory LibraryFilter.fromJson(Map<String, dynamic> json) => LibraryFilter(
    platforms: _setFrom<String>(json['platforms']),
    genres: _setFrom<String?>(json['genres']),
    tags: _setFrom<String>(json['tags']),
    stores: _setFrom<String>(json['stores']),
    owned: _boolFrom(json['owned']),
    fromRawg: _boolFrom(json['fromRawg']),
    endless: _boolFrom(json['endless']) ?? false,
  );

  static Set<T> _setFrom<T>(Object? value) =>
      value is List ? value.whereType<T>().toSet() : {};

  static bool? _boolFrom(Object? value) => value is bool ? value : null;
}

/// Opções que existem na biblioteca e em quantos jogos cada uma aparece, das
/// mais usadas para as menos usadas.
class LibraryFilterOptions {
  factory LibraryFilterOptions.from(List<Game> games) {
    final platforms = <String, int>{};
    final genres = <String?, int>{};
    final tags = <String, int>{};
    final stores = <String, int>{};
    for (final game in games) {
      LibraryFilter.platformsOf(game).toSet().forEach(platforms.add);
      genres.add(game.genre);
      game.tags.toSet().forEach(tags.add);
      game.stores.toSet().forEach(stores.add);
    }

    // "Sem gênero" fica sempre no fim do grupo.
    final withoutGenre = genres.remove(null);
    return LibraryFilterOptions._(
      platforms: _mostUsedFirst(platforms),
      genres: {..._mostUsedFirst(genres), null: ?withoutGenre},
      tags: _mostUsedFirst(tags),
      stores: _mostUsedFirst(stores),
      endless: games.where((g) => g.endless).length,
    );
  }

  const LibraryFilterOptions._({
    required this.platforms,
    required this.genres,
    required this.tags,
    required this.stores,
    required this.endless,
  });

  final Map<String, int> platforms;
  final Map<String?, int> genres;
  final Map<String, int> tags;
  final Map<String, int> stores;

  /// Quantos jogos sem fim existem.
  final int endless;

  static Map<T, int> _mostUsedFirst<T>(Map<T, int> counts) {
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : '${a.key}'.compareTo('${b.key}');
      });
    return Map.fromEntries(entries);
  }
}

extension<T> on Map<T, int> {
  /// Conta mais um.
  void add(T key) => this[key] = (this[key] ?? 0) + 1;
}
