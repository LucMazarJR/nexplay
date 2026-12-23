import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/game.dart';

enum LibrarySort {
  recentes('Adicionados recentemente'),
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
  });

  final Set<String> platforms;

  /// Aqui `null` é a opção "Sem gênero".
  final Set<String?> genres;

  final Set<String> tags;

  int get count => platforms.length + genres.length + tags.length;
  bool get isEmpty => count == 0;

  bool matches(Game game) =>
      (platforms.isEmpty || platformsOf(game).any(platforms.contains)) &&
      (genres.isEmpty || genres.contains(game.genre)) &&
      (tags.isEmpty || game.tags.any(tags.contains));

  /// Plataformas que valem para o filtro: a escolhida pela pessoa ou, sem
  /// ela, todas em que o jogo existe.
  static List<String> platformsOf(Game game) {
    final chosen = game.platform;
    return chosen == null ? game.platforms : [chosen];
  }

  LibraryFilter togglePlatform(String value) => LibraryFilter(
    platforms: _toggle(platforms, value),
    genres: genres,
    tags: tags,
  );

  LibraryFilter toggleGenre(String? value) => LibraryFilter(
    platforms: platforms,
    genres: _toggle(genres, value),
    tags: tags,
  );

  LibraryFilter toggleTag(String value) => LibraryFilter(
    platforms: platforms,
    genres: genres,
    tags: _toggle(tags, value),
  );

  static Set<T> _toggle<T>(Set<T> values, T value) =>
      values.contains(value) ? values.difference({value}) : {...values, value};

  /// Tira o que não existe mais na biblioteca (ex.: a última tag "Curto" foi
  /// apagada), para não sobrar um filtro que esconde tudo.
  LibraryFilter keepOnly(LibraryFilterOptions options) => LibraryFilter(
    platforms: platforms.where(options.platforms.containsKey).toSet(),
    genres: genres.where(options.genres.containsKey).toSet(),
    tags: tags.where(options.tags.containsKey).toSet(),
  );

  Map<String, dynamic> toJson() => {
    'platforms': platforms.toList(),
    'genres': genres.toList(),
    'tags': tags.toList(),
  };

  factory LibraryFilter.fromJson(Map<String, dynamic> json) => LibraryFilter(
    platforms: _setFrom<String>(json['platforms']),
    genres: _setFrom<String?>(json['genres']),
    tags: _setFrom<String>(json['tags']),
  );

  static Set<T> _setFrom<T>(Object? value) =>
      value is List ? value.whereType<T>().toSet() : {};
}

/// Opções que existem na biblioteca e em quantos jogos cada uma aparece, das
/// mais usadas para as menos usadas.
class LibraryFilterOptions {
  factory LibraryFilterOptions.from(List<Game> games) {
    final platforms = <String, int>{};
    final genres = <String?, int>{};
    final tags = <String, int>{};
    for (final game in games) {
      for (final platform in LibraryFilter.platformsOf(game).toSet()) {
        platforms[platform] = (platforms[platform] ?? 0) + 1;
      }
      genres[game.genre] = (genres[game.genre] ?? 0) + 1;
      for (final tag in game.tags.toSet()) {
        tags[tag] = (tags[tag] ?? 0) + 1;
      }
    }

    // "Sem gênero" fica sempre no fim do grupo.
    final withoutGenre = genres.remove(null);
    return LibraryFilterOptions._(_mostUsedFirst(platforms), {
      ..._mostUsedFirst(genres),
      null: ?withoutGenre,
    }, _mostUsedFirst(tags));
  }

  const LibraryFilterOptions._(this.platforms, this.genres, this.tags);

  final Map<String, int> platforms;
  final Map<String?, int> genres;
  final Map<String, int> tags;

  static Map<T, int> _mostUsedFirst<T>(Map<T, int> counts) {
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : '${a.key}'.compareTo('${b.key}');
      });
    return Map.fromEntries(entries);
  }
}
