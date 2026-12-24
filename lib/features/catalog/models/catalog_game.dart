import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Um jogo vindo da busca online (RAWG), ainda fora da biblioteca.
@immutable
class CatalogGame {
  const CatalogGame({
    required this.id,
    required this.name,
    this.year,
    this.releaseDate,
    this.comingSoon = false,
    this.genre,
    this.genreSlugs = const [],
    this.platforms = const [],
    this.tags = const [],
    this.imageUrl,
    this.playtime,
    this.rating,
    this.description,
    this.developer,
  });

  final int id;
  final String name;
  final int? year;
  final DateTime? releaseDate;

  /// Anunciado, mas ainda sem data.
  final bool comingSoon;

  /// Gênero principal em português.
  final String? genre;
  final List<String> genreSlugs;

  /// Famílias de plataforma ("PC", "Switch"...).
  final List<String> platforms;

  /// Tags em português.
  final List<String> tags;
  final String? imageUrl;

  /// Horas médias para jogar.
  final int? playtime;

  /// Nota média no RAWG (0 a 5).
  final double? rating;
  final String? description;
  final String? developer;

  /// "2017 · Metroidvania"
  String get meta => [year?.toString(), genre].whereType<String>().join(' · ');

  CatalogGame withDetails({String? description, String? developer}) {
    return CatalogGame(
      id: id,
      name: name,
      year: year,
      releaseDate: releaseDate,
      comingSoon: comingSoon,
      genre: genre,
      genreSlugs: genreSlugs,
      platforms: platforms,
      tags: tags,
      imageUrl: imageUrl,
      playtime: playtime,
      rating: rating,
      description: description ?? this.description,
      developer: developer ?? this.developer,
    );
  }

  /// Transforma em um jogo da biblioteca.
  Game toGame({required GameStatus status, String? platform}) {
    return Game(
      id: Game.newId(),
      name: name,
      status: status,
      addedAt: DateTime.now(),
      genre: genre,
      platform: platform ?? (platforms.length == 1 ? platforms.first : null),
      platforms: platforms,
      tags: tags,
      description: description,
      developer: developer,
      releaseYear: year,
      releaseDate: releaseDate,
      comingSoon: comingSoon,
      coverUrl: imageUrl,
      rawgId: id,
      playtimeHours: (playtime ?? 0) > 0 ? playtime : null,
    );
  }
}
