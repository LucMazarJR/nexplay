import 'dart:math';

import 'package:nexplay/core/stable_hash.dart';
import 'package:nexplay/features/catalog/models/catalog_game.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Quanto cada tipo de característica pesa na comparação entre dois jogos.
enum _Kind {
  genre(1, 1),
  tag(0.7, 0.8),
  duration(0.3, 0.8),
  platform(0.2, 0);

  const _Kind(this.taste, this.vibe);

  /// Peso para saber se a pessoa vai gostar.
  final double taste;

  /// Peso para saber se dois jogos têm o mesmo clima: aqui o tamanho conta
  /// bastante e a plataforma, nada.
  final double vibe;
}

/// Uma característica: (gênero, "RPG"), (tag, "Difícil")...
typedef _Feature = (_Kind, String);

/// Um jogo (ou o gosto da pessoa) como vetor: característica -> força.
typedef _Vector = Map<_Feature, double>;

/// O que o recomendador enxerga de um jogo, venha da biblioteca, do RAWG ou
/// de um gesto antigo. Qualquer campo pode faltar.
class GameTraits {
  GameTraits.ofGame(Game game)
    : id = game.id,
      rawgId = game.rawgId,
      name = game.name,
      genre = game.genre,
      tags = game.tags,
      platforms = game.platform == null ? game.platforms : [game.platform!],
      playtimeHours = game.playtimeHours;

  GameTraits.ofCatalog(CatalogGame game)
    : id = null,
      rawgId = game.id,
      name = game.name,
      genre = game.genre,
      tags = game.tags,
      platforms = game.platforms,
      playtimeHours = game.playtime;

  GameTraits.ofSignal(SwipeSignal signal)
    : id = signal.gameId,
      rawgId = signal.rawgId,
      name = signal.gameName,
      genre = signal.genre,
      tags = signal.tags,
      platforms = const [],
      playtimeHours = null;

  final String? id;
  final int? rawgId;
  final String name;
  final String? genre;
  final List<String> tags;
  final List<String> platforms;
  final int? playtimeHours;

  Iterable<_Feature> get _features => [
    if (genre != null) (_Kind.genre, genre!),
    for (final tag in tags) (_Kind.tag, tag),
    for (final platform in platforms) (_Kind.platform, platform),
    // O RAWG usa 0 quando não sabe a duração.
    if (playtimeHours case final hours? when hours > 0)
      (
        _Kind.duration,
        // A média do RAWG conta quem parou no começo, então é bem menor que a
        // duração de verdade: metade dos jogos fica abaixo de 5 horas.
        hours <= 5 ? 'curto' : (hours < 15 ? 'médio' : 'longo'),
      ),
  ];

  bool _isSameGame(GameTraits other) =>
      (id != null && id == other.id) ||
      (rawgId != null && rawgId == other.rawgId) ||
      name.toLowerCase() == other.name.toLowerCase();

  bool _sharesStyle(GameTraits other) =>
      (genre != null && genre == other.genre) || tags.any(other.tags.contains);
}

/// Um jogo de que a pessoa gostou, e quanto.
typedef _Liked = ({GameTraits traits, _Vector vector, double weight});

/// Um jogo jogado há pouco. A força vai de 1 (agora) até perto de 0.
typedef _Recent = ({Game game, _Vector vibe, double strength});

/// Um jogo na disputa por um lugar no baralho. A sorte vai de 0 a 1.
typedef _Candidate<T> = ({T item, String? genre, double luck, double score});

/// Ordena jogos pelo gosto da pessoa, tudo no aparelho.
///
/// Cada jogo vira um vetor de características (um "embedding" montado à mão).
/// O perfil é a média dos vetores dos jogos de que a pessoa gostou, menos uma
/// parte dos que ela pulou ou avaliou mal. A nota de um jogo é o quanto o
/// vetor dele aponta para o mesmo lado do perfil.
///
/// Duas coisas de curto prazo mexem nessa nota: o que a pessoa curtiu nos
/// últimos cards puxa os parecidos, e, com [vary], o que ela acabou de jogar
/// afasta os de clima igual (depois de um RPG longo por turnos, outra coisa).
class Recommender {
  Recommender({
    required List<Game> library,
    List<SwipeSignal> signals = const [],
    bool vary = true,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    _countFeatures(library);
    _learnFromLibrary(library, today);
    _learnFromSignals(library, signals, today);
    _addToProfile(_liked.map((l) => (l.vector, l.weight)), 1);
    _addToProfile(_disliked, -0.5);
    if (vary) _findRecent(library, today);
  }

  /// Em quantos jogos da biblioteca cada característica aparece.
  final Map<_Feature, int> _featureCount = {};

  /// Quantos jogos da biblioteca têm cada tipo de informação.
  final Map<_Kind, int> _kindCount = {};

  final List<_Liked> _liked = [];
  final List<(_Vector, double)> _disliked = [];
  final _Vector _profile = {};

  /// Pulos recentes por jogo: 1 agora, perto de 0 depois de um mês.
  final Map<Object, double> _recentSkips = {};

  /// O que a pessoa anda curtindo nos cards, neste dia ou no anterior.
  final _Vector _mood = {};

  /// Do mais recente para o mais antigo. Vazio quando não é para variar.
  final List<_Recent> _recent = [];

  /// O jogo de que o Escolher está tentando variar, se houver.
  Game? get varyingFrom => _recent.firstOrNull?.game;

  void _countFeatures(List<Game> library) {
    for (final game in library) {
      final features = GameTraits.ofGame(game)._features.toSet();
      for (final feature in features) {
        _featureCount[feature] = (_featureCount[feature] ?? 0) + 1;
      }
      for (final kind in features.map((f) => f.$1).toSet()) {
        _kindCount[kind] = (_kindCount[kind] ?? 0) + 1;
      }
    }
  }

  /// Quanto cada nota cheia pesa no gosto, de 1 a 5.
  static const _ratingWeights = [-1.0, -0.5, 0.2, 0.7, 1.0];

  /// As notas quebradas ficam no meio das duas cheias: 3,5 pesa 0,45.
  static double _weightOfRating(double rating) {
    final below = rating.floor().clamp(1, 4);
    final from = _ratingWeights[below - 1];
    final to = _ratingWeights[below];
    return from + (to - from) * (rating - below);
  }

  void _learnFromLibrary(List<Game> library, DateTime now) {
    for (final game in library) {
      final weight = switch (game.status) {
        // Estar na fila ainda não diz se a pessoa gosta.
        GameStatus.novo => 0.0,
        GameStatus.jogando || GameStatus.continuar => 0.5,
        GameStatus.larguei => -0.7,
        GameStatus.finalizado => switch (game.rating) {
          null => 0.5,
          final rating => _weightOfRating(rating),
        },
      };
      // O que foi jogado há pouco diz mais sobre o gosto de agora.
      final days = game.daysSincePlayed(now: now);
      final recent = days == null ? 0 : pow(0.5, max(0, days) / 60);
      _learn(GameTraits.ofGame(game), weight * (1 + recent));
    }
  }

  void _learnFromSignals(
    List<Game> library,
    List<SwipeSignal> signals,
    DateTime now,
  ) {
    final byId = {for (final game in library) game.id: game};
    final latest = <(_Vector, double)>[];
    for (final signal in signals) {
      final game = byId[signal.gameId];
      final traits = game == null
          ? GameTraits.ofSignal(signal)
          : GameTraits.ofGame(game);
      final hours = max(0, now.difference(signal.at).inHours);
      if (hours < 48) {
        final weight = (signal.liked ? 1 : -0.2) * pow(0.5, hours / 12);
        latest.add((_vectorOf(traits), weight.toDouble()));
      }

      final days = hours ~/ 24;
      if (!signal.liked) {
        final strength = pow(0.5, days / 7).toDouble();
        for (final key in [?signal.gameId, ?signal.rawgId]) {
          _recentSkips[key] = max(_recentSkips[key] ?? 0, strength);
        }
      }

      // Depois que a pessoa joga, o status e a nota dizem mais que o gesto.
      if (game != null && game.status != GameStatus.novo) continue;
      // Gosto muda: a cada dois meses o gesto vale metade.
      final age = pow(0.5, days / 60).toDouble();
      _learn(traits, (signal.liked ? 0.5 : -0.25) * age);
    }
    // Uma curtida só já conta, mas pouco; várias parecidas contam mais.
    _addTo(_mood, latest, 1);
  }

  void _findRecent(List<Game> library, DateTime now) {
    for (final game in library) {
      final days = game.daysSincePlayed(now: now);
      final strength = game.status == GameStatus.jogando
          ? 1.0
          : days == null
          ? 0.0
          // Perde metade da força por mês.
          : pow(0.5, max(0, days) / 30).toDouble();
      if (strength < 0.1) continue;
      final vibe = _vectorOf(GameTraits.ofGame(game), vibe: true);
      if (vibe.isEmpty) continue;
      _recent.add((game: game, vibe: vibe, strength: strength));
    }
    final never = DateTime(0);
    _recent.sort((a, b) {
      final byStrength = b.strength.compareTo(a.strength);
      return byStrength != 0
          ? byStrength
          : (b.game.lastPlayedAt ?? never).compareTo(
              a.game.lastPlayedAt ?? never,
            );
    });
  }

  void _learn(GameTraits traits, double weight) {
    final vector = _vectorOf(traits);
    if (vector.isEmpty || weight == 0) return;
    if (weight > 0) {
      _liked.add((traits: traits, vector: vector, weight: weight));
    } else {
      _disliked.add((vector, -weight));
    }
  }

  /// Soma a média de [sources] no perfil. É média, e não soma, para centenas
  /// de pulos não apagarem o que a pessoa gosta. O "+ 2" segura o perfil
  /// enquanto o histórico é pequeno.
  void _addToProfile(Iterable<(_Vector, double)> sources, double factor) =>
      _addTo(_profile, sources, factor);

  static void _addTo(
    _Vector target,
    Iterable<(_Vector, double)> sources,
    double factor,
  ) {
    final total = sources.fold(2.0, (sum, source) => sum + source.$2.abs());
    for (final (vector, weight) in sources) {
      vector.forEach((feature, value) {
        target[feature] =
            (target[feature] ?? 0) + factor * weight * value / total;
      });
    }
  }

  _Vector _vectorOf(GameTraits traits, {bool vibe = false}) {
    final vector = {
      for (final feature in traits._features)
        if (vibe ? feature.$1.vibe > 0 : true)
          feature:
              (vibe ? feature.$1.vibe : feature.$1.taste) * _rarity(feature),
    };
    final length = sqrt(vector.values.fold(0.0, (sum, v) => sum + v * v));
    // Jogos completos ficam com tamanho 1. Quem só tem uma informação fraca
    // (a plataforma, por exemplo) fica menor, para não ir ao topo por isso.
    final size = max(length, 0.5);
    return vector.map((feature, value) => MapEntry(feature, value / size));
  }

  /// De 0 a 1. O que quase todo jogo tem ajuda pouco a escolher. A conta só
  /// olha jogos com aquele tipo de informação, porque muitos vêm sem.
  double _rarity(_Feature feature) {
    final total = _kindCount[feature.$1] ?? 0;
    if (total == 0) return 1;
    final count = max(1, _featureCount[feature] ?? 0);
    return log(1 + total / count) / log(1 + total);
  }

  static double _similarity(_Vector a, _Vector b) {
    final (small, large) = a.length < b.length ? (a, b) : (b, a);
    var sum = 0.0;
    small.forEach((feature, value) => sum += value * (large[feature] ?? 0));
    return sum;
  }

  /// Ordena [items] do que mais combina para o que menos combina.
  ///
  /// A ordem recebida desempata e conta um pouquinho: passe a fila já
  /// embaralhada ([dailyShuffle]) ou a lista do RAWG por popularidade. Quem
  /// não tem histórico, ou jogos sem dados, ficam nessa ordem.
  ///
  /// [groupOf] mistura grupos de jogos: diz de qual grupo é cada um e que parte
  /// dos cards é dele. Dentro do grupo, a ordem é a do gosto.
  ///
  /// [previous] são os jogos mostrados logo antes, para a variedade valer
  /// também na emenda.
  List<T> rank<T>(
    List<T> items,
    GameTraits Function(T) traitsOf, {
    (Object, double) Function(T)? groupOf,
    List<GameTraits> previous = const [],
  }) {
    final byScore = [
      for (final (index, item) in items.indexed)
        _scored(item, traitsOf(item), 1 - index / items.length),
    ]..sort((a, b) => b.score.compareTo(a.score));
    final pool = groupOf == null ? byScore : _mixed(byScore, groupOf);

    final genres = [for (final traits in previous) traits.genre];
    final result = <T>[];
    while (pool.isNotEmpty) {
      // Depois de dois do mesmo gênero, vem outro (se houver).
      final repeated =
          genres.length > 1 && genres.last == genres[genres.length - 2]
          ? genres.last
          : null;
      final other = repeated == null
          ? 0
          : pool.indexWhere((candidate) => candidate.genre != repeated);
      final next = pool.removeAt(max(0, other));
      genres.add(next.genre);
      result.add(next.item);
    }
    return result;
  }

  /// Intercala os grupos na proporção de cada um. Quem tem metade dos cards
  /// aparece, em média, a cada dois; o sorteio do dia ([_Candidate.luck]) muda
  /// o ponto exato, para a mistura não ser sempre igual.
  static List<_Candidate<T>> _mixed<T>(
    List<_Candidate<T>> ranked,
    (Object, double) Function(T) groupOf,
  ) {
    final counts = <Object, int>{};
    final turns = [
      for (final candidate in ranked)
        if (groupOf(candidate.item) case (final group, final share))
          (
            turn:
                ((counts[group] = (counts[group] ?? 0) + 1) - candidate.luck) /
                share,
            candidate: candidate,
          ),
    ]..sort((a, b) => a.turn.compareTo(b.turn));
    return [for (final (turn: _, :candidate) in turns) candidate];
  }

  _Candidate<T> _scored<T>(T item, GameTraits traits, double luck) => (
    item: item,
    genre: traits.genre,
    luck: luck,
    score: scoreOf(traits).values.fold(0.1 * luck, (sum, part) => sum + part),
  );

  /// As partes da nota de [traits], já com o peso de cada uma. Só falta a sorte
  /// do dia. Ficam guardadas em cada gesto ([SwipeSignal.score]).
  Map<String, double> scoreOf(GameTraits traits) {
    final skipped = max(
      _recentSkips[traits.id] ?? 0,
      _recentSkips[traits.rawgId] ?? 0,
    );
    final vector = _vectorOf(traits);
    return {
      'taste': _similarity(vector, _profile),
      'mood': 0.5 * _similarity(vector, _mood),
      'skipped': -0.5 * skipped,
      'repeated': -0.4 * _sameVibe(traits),
    };
  }

  /// De 0 a 1: o quanto [traits] repete o clima do que foi jogado há pouco.
  double _sameVibe(GameTraits traits) {
    if (_recent.isEmpty) return 0;
    final vibe = _vectorOf(traits, vibe: true);
    return _recent
        .map((r) => r.strength * _similarity(r.vibe, vibe))
        .reduce(max);
  }

  /// O nome do último jogo, quando [traits] é bem diferente dele.
  String? differentFrom(GameTraits traits) {
    if (_recent.isEmpty) return null;
    final vibe = _vectorOf(traits, vibe: true);
    if (vibe.isEmpty || _similarity(_recent.first.vibe, vibe) > 0.1) {
      return null;
    }
    return _recent.first.game.name;
  }

  /// Os gêneros que mais pesam no perfil, em português. O do jogo que a pessoa
  /// acabou de jogar fica de fora, para variar.
  List<String> topGenres(int limit) {
    final tired = {
      for (final recent in _recent)
        if (recent.strength > 0.5) recent.game.genre,
    };
    final genres =
        _profile.entries
            .where((e) => e.key.$1 == _Kind.genre && e.value > 0)
            .where((e) => !tired.contains(e.key.$2))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final entry in genres.take(limit)) entry.key.$2];
  }

  /// O que mais pesou para este jogo, em uma frase. Nulo quando o gosto da
  /// pessoa não explica a posição dele.
  String? reasonFor(GameTraits traits) {
    final vector = _vectorOf(traits);
    final others = [
      for (final liked in _liked)
        if (!liked.traits._isSameGame(traits)) liked,
    ];
    if (others.isEmpty || _similarity(vector, _profile) < 0.02) return null;

    double influence(_Liked liked) =>
        liked.weight * _similarity(liked.vector, vector);
    final closest = others.reduce(
      (a, b) => influence(b) > influence(a) ? b : a,
    );
    if (_similarity(closest.vector, vector) >= 0.6 &&
        closest.traits._sharesStyle(traits)) {
      return 'Parecido com ${closest.traits.name}';
    }

    double share(_Feature feature) =>
        vector[feature]! * (_profile[feature] ?? 0);
    final top = vector.keys.reduce((a, b) => share(b) > share(a) ? b : a);
    final examples = others.where((l) => l.vector.containsKey(top)).toList();
    if (examples.isEmpty) return null;

    final (kind, value) = top;
    // Um jogo só não é costume.
    if (examples.length == 1) {
      if (kind == _Kind.platform || kind == _Kind.duration) return null;
      return '$value, como ${examples.single.traits.name}';
    }
    return switch (kind) {
      _Kind.genre => 'Você costuma gostar de $value',
      _Kind.tag => 'Você costuma gostar da tag $value',
      _Kind.platform => 'Você costuma jogar no $value',
      _Kind.duration => switch (value) {
        'curto' => 'Você costuma gostar de jogos curtos',
        'médio' => 'Você costuma gostar de jogos de duração média',
        _ => 'Você costuma gostar de jogos longos',
      },
    };
  }
}

/// Embaralha de um jeito que não muda durante o dia e nem quando entra ou sai
/// um jogo: cada um tem a própria posição, tirada do id e da data.
List<Game> dailyShuffle(List<Game> games, DateTime day) {
  int position(Game game) =>
      stableHash('${game.id}|${day.year}-${day.month}-${day.day}');

  final positions = {for (final game in games) game.id: position(game)};
  return [...games]
    ..sort((a, b) => positions[a.id]!.compareTo(positions[b.id]!));
}
