import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';
import 'package:nexplay/features/library/models/game_options.dart';

enum GameStatus {
  novo('Novo', AppColors.statusNovo),

  /// O que a pessoa está jogando agora. Em geral é um só.
  jogando('Jogando', AppColors.statusJogando),

  /// Já jogou e pretende voltar. O que falta fazer vai nas anotações.
  continuar('Continuar', AppColors.statusContinuar),
  finalizado('Finalizado', AppColors.statusFinalizado),

  /// Desistiu: some do Escolher e ensina o que não recomendar.
  larguei('Larguei', AppColors.statusLarguei);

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
    this.releaseDate,
    this.comingSoon = false,
    this.coverUrl,
    this.coverPath,
    this.rawgId,
    this.playtimeHours,
    this.lastPlayedAt,
    this.stores = const [],
    this.endless = false,
    this.upNextAt,
    this.franchise,
    this.statusAt,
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

  /// Nota de 1 a 5, com uma casa decimal. Só aparece quando o jogo está
  /// finalizado.
  final double? rating;

  final String notes;
  final String? description;
  final String? developer;
  final int? releaseYear;

  /// Dia do lançamento. Nulo quando não se sabe.
  final DateTime? releaseDate;

  /// Anunciado, mas ainda sem data para sair.
  final bool comingSoon;

  /// Capa vinda da internet (RAWG).
  final String? coverUrl;

  /// Capa escolhida da galeria, salva na pasta do app.
  final String? coverPath;

  final int? rawgId;

  /// Tempo médio para jogar, em horas (RAWG).
  final int? playtimeHours;

  /// Última vez que a pessoa jogou. Nulo quando ela nunca registrou.
  final DateTime? lastPlayedAt;

  /// Onde a pessoa tem o jogo ("Steam", "GOG"...). Vazio se ainda não tem.
  final List<String> stores;

  /// Jogo sem final (Minecraft, The Sims). Fica em Finalizado, mas dá para
  /// voltar a ele sempre.
  final bool endless;

  /// Quando entrou na lista de Próximos. Nulo se não está nela.
  final DateTime? upNextAt;

  /// Série escolhida pela pessoa. Nulo: o app descobre pelo nome. Vazio: ela
  /// disse que não é de nenhuma.
  final String? franchise;

  /// Quando o status mudou pela última vez.
  final DateTime? statusAt;

  /// A última novidade: entrou na biblioteca, mudou de status ou foi jogado.
  DateTime get latestAt => [
    addedAt,
    ?statusAt,
    ?lastPlayedAt,
  ].reduce((a, b) => b.isAfter(a) ? b : a);

  bool get owned => stores.any(GameOptions.ownedStores.contains);

  String get statusLabel =>
      status == GameStatus.finalizado && endless ? 'Sem fim' : status.label;

  /// Ainda não saiu, então não dá para jogar. Quem já começou, no acesso
  /// antecipado, não conta.
  bool isUpcoming({DateTime? now}) =>
      status == GameStatus.novo &&
      (comingSoon || (releaseDate?.isAfter(now ?? DateTime.now()) ?? false));

  /// Entra no Escolher: nunca jogado, para continuar ou sem fim.
  bool get isPlayable =>
      (status == GameStatus.novo && !isUpcoming()) ||
      status == GameStatus.continuar ||
      (status == GameStatus.finalizado && endless);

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
    DateTime? addedAt,
    String? name,
    GameStatus? status,
    String? genre,
    String? platform,
    List<String>? platforms,
    List<String>? tags,
    double? rating,
    String? notes,
    String? description,
    String? developer,
    int? releaseYear,
    DateTime? releaseDate,
    bool? comingSoon,
    String? coverUrl,
    String? coverPath,
    int? playtimeHours,
    DateTime? lastPlayedAt,
    List<String>? stores,
    bool? endless,
    DateTime? upNextAt,
    bool leaveUpNext = false,
    String? Function()? franchise,
    DateTime? statusAt,
  }) {
    return Game(
      id: id,
      name: name ?? this.name,
      status: status ?? this.status,
      addedAt: addedAt ?? this.addedAt,
      genre: genre ?? this.genre,
      platform: platform ?? this.platform,
      platforms: platforms ?? this.platforms,
      tags: tags ?? this.tags,
      rating: rating ?? this.rating,
      notes: notes ?? this.notes,
      description: description ?? this.description,
      developer: developer ?? this.developer,
      releaseYear: releaseYear ?? this.releaseYear,
      releaseDate: releaseDate ?? this.releaseDate,
      comingSoon: comingSoon ?? this.comingSoon,
      coverUrl: coverUrl ?? this.coverUrl,
      coverPath: coverPath ?? this.coverPath,
      rawgId: rawgId,
      playtimeHours: playtimeHours ?? this.playtimeHours,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      stores: stores ?? this.stores,
      endless: endless ?? this.endless,
      upNextAt: leaveUpNext ? null : upNextAt ?? this.upNextAt,
      franchise: franchise == null ? this.franchise : franchise(),
      statusAt: statusAt ?? this.statusAt,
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
    'releaseDate': releaseDate?.toIso8601String(),
    'comingSoon': comingSoon,
    'coverUrl': coverUrl,
    'coverPath': coverPath,
    'rawgId': rawgId,
    'playtimeHours': playtimeHours,
    'lastPlayedAt': lastPlayedAt?.toIso8601String(),
    'stores': stores,
    'endless': endless,
    'upNextAt': upNextAt?.toIso8601String(),
    'franchise': franchise,
    'statusAt': statusAt?.toIso8601String(),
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
      rating: (json['rating'] as num?)?.toDouble(),
      notes: json['notes'] as String? ?? '',
      description: json['description'] as String?,
      developer: json['developer'] as String?,
      releaseYear: (json['releaseYear'] as num?)?.toInt(),
      releaseDate: DateTime.tryParse(json['releaseDate'] as String? ?? ''),
      comingSoon: json['comingSoon'] as bool? ?? false,
      coverUrl: json['coverUrl'] as String?,
      coverPath: json['coverPath'] as String?,
      rawgId: (json['rawgId'] as num?)?.toInt(),
      playtimeHours: (json['playtimeHours'] as num?)?.toInt(),
      lastPlayedAt: DateTime.tryParse(json['lastPlayedAt'] as String? ?? ''),
      stores: _stringList(json['stores']),
      endless: json['endless'] as bool? ?? false,
      upNextAt: DateTime.tryParse(json['upNextAt'] as String? ?? ''),
      franchise: json['franchise'] as String?,
      statusAt: DateTime.tryParse(json['statusAt'] as String? ?? ''),
    );
  }

  static List<String> _stringList(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];

  /// Cria um id único e simples, sem precisar de pacote extra.
  static String newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);
}

/// Registro de um gesto no Escolher. O recomendador aprende com eles, e a nota
/// do momento serve para conferir depois se ele acerta. Vai junto no backup.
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
    this.group,
    this.score = const {},
    this.drawn = false,
    this.playedAt,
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

  /// De que parte do baralho veio: "novos", "continuar" ou "semFim". Nulo para
  /// os do RAWG.
  final String? group;

  /// As partes da nota que o jogo tinha antes do gesto. Vazio nos gestos
  /// antigos, de quando isso não era guardado.
  final Map<String, double> score;

  /// Veio do botão de sortear, sem depender da nota. Comparar estes com os
  /// outros mostra se a ordem ajuda.
  final bool drawn;

  /// Quando o jogo curtido começou a ser jogado.
  final DateTime? playedAt;

  SwipeSignal played(DateTime when) => SwipeSignal(
    gameName: gameName,
    liked: liked,
    source: source,
    at: at,
    gameId: gameId,
    rawgId: rawgId,
    genre: genre,
    tags: tags,
    group: group,
    score: score,
    drawn: drawn,
    playedAt: when,
  );

  Map<String, dynamic> toJson() => {
    'gameName': gameName,
    'liked': liked,
    'source': source,
    'at': at.toIso8601String(),
    'gameId': gameId,
    'rawgId': rawgId,
    'genre': genre,
    'tags': tags,
    'group': group,
    // Quatro casas bastam e deixam o registro menor.
    'score': {
      for (final MapEntry(:key, :value) in score.entries)
        key: (value * 10000).round() / 10000,
    },
    'drawn': drawn,
    'playedAt': playedAt?.toIso8601String(),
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
    group: json['group'] as String?,
    score: {
      if (json['score'] case final Map<String, dynamic> score)
        for (final MapEntry(:key, :value) in score.entries)
          if (value is num) key: value.toDouble(),
    },
    drawn: json['drawn'] as bool? ?? false,
    playedAt: DateTime.tryParse(json['playedAt'] as String? ?? ''),
  );
}
