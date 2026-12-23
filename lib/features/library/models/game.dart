import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';

enum GameStatus {
  novo('Novo', AppColors.statusNovo),
  jogando('Jogando', AppColors.statusJogando),
  finalizado('Finalizado', AppColors.statusFinalizado);

  const GameStatus(this.label, this.color);

  final String label;
  final Color color;

  /// Fundo translúcido usado quando o status está selecionado.
  Color get tint => color.withValues(alpha: 0.16);

  static GameStatus fromName(String? name) => GameStatus.values.firstWhere(
    (s) => s.name == name,
    orElse: () => GameStatus.novo,
  );
}

/// Um jogo da biblioteca do usuário.
@immutable
class Game {
  const Game({
    required this.id,
    required this.name,
    required this.status,
    required this.addedAt,
    this.genre,
    this.platform,
    this.platforms = const [],
    this.tags = const [],
    this.rating,
    this.notes = '',
    this.description,
    this.developer,
    this.releaseYear,
    this.coverUrl,
    this.coverPath,
    this.rawgId,
    this.playtimeHours,
    this.lastPlayedAt,
  });

  final String id;
  final String name;
  final GameStatus status;
  final DateTime addedAt;

  /// Gênero principal, em português ("RPG", "Plataforma"...).
  final String? genre;

  /// Plataforma onde a pessoa joga.
  final String? platform;

  /// Plataformas em que o jogo existe (vem do RAWG).
  final List<String> platforms;

  final List<String> tags;

  /// Nota de 1 a 5. Só aparece quando o jogo está finalizado.
  final int? rating;

  final String notes;
  final String? description;
  final String? developer;
  final int? releaseYear;

  /// Capa vinda da internet (RAWG).
  final String? coverUrl;

  /// Capa escolhida da galeria, salva na pasta do app.
  final String? coverPath;

  final int? rawgId;

  /// Tempo médio para jogar, em horas (RAWG).
  final int? playtimeHours;

  /// Última vez que a pessoa jogou. Nulo quando ela nunca registrou.
  final DateTime? lastPlayedAt;

  bool get hasRating => status == GameStatus.finalizado && rating != null;

  /// Plataforma para exibir: a escolhida ou, se só existir uma, essa.
  String? get displayPlatform =>
      platform ?? (platforms.length == 1 ? platforms.first : null);

  /// Dias de calendário desde a última vez que jogou: ontem à noite já é 1.
  int? daysSincePlayed({DateTime? now}) {
    final played = lastPlayedAt;
    if (played == null) return null;
    final today = now ?? DateTime.now();
    return DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(played.year, played.month, played.day)).inDays;
  }

  /// "Metroidvania · Switch"
  String get meta => [genre, displayPlatform].whereType<String>().join(' · ');

  Game copyWith({
    String? name,
    GameStatus? status,
    String? genre,
    String? platform,
    List<String>? platforms,
    List<String>? tags,
    int? rating,
    String? notes,
    String? description,
    String? developer,
    int? releaseYear,
    String? coverUrl,
    String? coverPath,
    int? playtimeHours,
    DateTime? lastPlayedAt,
  }) {
    return Game(
      id: id,
      name: name ?? this.name,
      status: status ?? this.status,
      addedAt: addedAt,
      genre: genre ?? this.genre,
      platform: platform ?? this.platform,
      platforms: platforms ?? this.platforms,
      tags: tags ?? this.tags,
      rating: rating ?? this.rating,
      notes: notes ?? this.notes,
      description: description ?? this.description,
      developer: developer ?? this.developer,
      releaseYear: releaseYear ?? this.releaseYear,
      coverUrl: coverUrl ?? this.coverUrl,
      coverPath: coverPath ?? this.coverPath,
      rawgId: rawgId,
      playtimeHours: playtimeHours ?? this.playtimeHours,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'status': status.name,
    'addedAt': addedAt.toIso8601String(),
    'genre': genre,
    'platform': platform,
    'platforms': platforms,
    'tags': tags,
    'rating': rating,
    'notes': notes,
    'description': description,
    'developer': developer,
    'releaseYear': releaseYear,
    'coverUrl': coverUrl,
    'coverPath': coverPath,
    'rawgId': rawgId,
    'playtimeHours': playtimeHours,
    'lastPlayedAt': lastPlayedAt?.toIso8601String(),
  };

  factory Game.fromJson(Map<String, dynamic> json) {
    return Game(
      id: json['id'] as String,
      name: json['name'] as String,
      status: GameStatus.fromName(json['status'] as String?),
      addedAt:
          DateTime.tryParse(json['addedAt'] as String? ?? '') ?? DateTime.now(),
      genre: json['genre'] as String?,
      platform: json['platform'] as String?,
      platforms: _stringList(json['platforms']),
      tags: _stringList(json['tags']),
      rating: (json['rating'] as num?)?.toInt(),
      notes: json['notes'] as String? ?? '',
      description: json['description'] as String?,
      developer: json['developer'] as String?,
      releaseYear: (json['releaseYear'] as num?)?.toInt(),
      coverUrl: json['coverUrl'] as String?,
      coverPath: json['coverPath'] as String?,
      rawgId: (json['rawgId'] as num?)?.toInt(),
      playtimeHours: (json['playtimeHours'] as num?)?.toInt(),
      lastPlayedAt: DateTime.tryParse(json['lastPlayedAt'] as String? ?? ''),
    );
  }

  static List<String> _stringList(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];

  /// Cria um id único e simples, sem precisar de pacote extra.
  static String newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);
}

/// Registro de um gesto no Descobrir. O recomendador aprende com eles.
@immutable
class SwipeSignal {
  const SwipeSignal({
    required this.gameName,
    required this.liked,
    required this.source,
    required this.at,
    this.gameId,
    this.rawgId,
    this.genre,
    this.tags = const [],
  });

  final String gameName;
  final bool liked;

  /// "fila" ou "novos".
  final String source;
  final DateTime at;
  final String? gameId;
  final int? rawgId;

  /// Guardados aqui porque um jogo sugerido e pulado não fica na biblioteca.
  final String? genre;
  final List<String> tags;

  Map<String, dynamic> toJson() => {
    'gameName': gameName,
    'liked': liked,
    'source': source,
    'at': at.toIso8601String(),
    'gameId': gameId,
    'rawgId': rawgId,
    'genre': genre,
    'tags': tags,
  };

  factory SwipeSignal.fromJson(Map<String, dynamic> json) => SwipeSignal(
    gameName: json['gameName'] as String? ?? '',
    liked: json['liked'] as bool? ?? false,
    source: json['source'] as String? ?? '',
    at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
    gameId: json['gameId'] as String?,
    rawgId: (json['rawgId'] as num?)?.toInt(),
    genre: json['genre'] as String?,
    tags: Game._stringList(json['tags']),
  );
}
