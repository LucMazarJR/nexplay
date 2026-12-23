import 'package:nexplay/features/library/models/game.dart';

/// Há quanto tempo a pessoa não joga, para retomar jogos já começados.
enum LastPlayed {
  qualquer('Qualquer', 0),
  umMes('Mais de 1 mês', 30),
  seisMeses('Mais de 6 meses', 182),
  umAno('Mais de 1 ano', 365);

  const LastPlayed(this.label, this.days);

  final String label;
  final int days;
}

/// Filtros escolhidos no Descobrir.
class DiscoverFilter {
  const DiscoverFilter({
    this.platform,
    this.genre,
    this.started = false,
    this.lastPlayed = LastPlayed.qualquer,
  });

  final String? platform;
  final String? genre;

  /// Falso: jogos na fila (Novo). Verdadeiro: já começados (Jogando).
  final bool started;

  /// Só vale para os já começados.
  final LastPlayed lastPlayed;

  /// O que está ligado e também vale para as sugestões do RAWG.
  List<String> get catalogLabels => [?platform, ?genre];

  /// Tudo o que está ligado, para mostrar na tela.
  List<String> get labels => [
    ...catalogLabels,
    if (started) 'Já começados',
    if (started && lastPlayed != LastPlayed.qualquer) lastPlayed.label,
  ];

  bool matches(Game game, {DateTime? now}) {
    if (!_matchesExceptDate(game)) return false;
    if (!started) return true;
    final days = game.daysSincePlayed(now: now);
    // Sem registro não dá para afirmar há quanto tempo a pessoa parou, então o
    // jogo só aparece em "Qualquer".
    if (days == null) return lastPlayed == LastPlayed.qualquer;
    // Com "Qualquer" (0 dias), só fica de fora quem já jogou hoje: não há o
    // que retomar.
    return days > lastPlayed.days;
  }

  /// Jogos que ficaram de fora só por não terem registro da última vez.
  int countUndated(List<Game> games) {
    if (!started || lastPlayed == LastPlayed.qualquer) return 0;
    return games
        .where((g) => g.lastPlayedAt == null && _matchesExceptDate(g))
        .length;
  }

  bool _matchesExceptDate(Game game) {
    if (game.status != (started ? GameStatus.jogando : GameStatus.novo)) {
      return false;
    }
    if (genre != null && game.genre != genre) return false;
    return platform == null ||
        game.platform == platform ||
        game.platforms.contains(platform);
  }
}
