import 'package:flutter/foundation.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Os grupos de jogos da biblioteca que entram no baralho.
enum DeckGroup {
  novos('Novos', 0.6),
  continuar('Continuar', 0.25),
  semFim('Sem fim', 0.15);

  const DeckGroup(this.label, this.share);

  final String label;

  /// Que parte dos cards é deste grupo. Os sem fim são poucos, mas sempre dá
  /// vontade de voltar a eles, então aparecem bem mais que na proporção real.
  final double share;

  /// Nulo para o que não entra: o que está sendo jogado, terminou ou foi
  /// largado.
  static DeckGroup? of(Game game) => switch (game.status) {
    GameStatus.novo => novos,
    GameStatus.continuar => continuar,
    GameStatus.finalizado => game.endless ? semFim : null,
    GameStatus.jogando || GameStatus.larguei => null,
  };
}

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

/// Filtros escolhidos no Escolher.
@immutable
class PickFilter {
  const PickFilter({
    this.groups = allGroups,
    this.lastPlayed = LastPlayed.qualquer,
    this.owned,
    this.platform,
    this.genre,
    this.vary = true,
  });

  static const allGroups = {
    DeckGroup.novos,
    DeckGroup.continuar,
    DeckGroup.semFim,
  };

  final Set<DeckGroup> groups;

  /// Só vale sem os novos, que nunca foram jogados.
  final LastPlayed lastPlayed;

  /// Verdadeiro: só o que a pessoa já tem. Falso: só o que falta conseguir.
  final bool? owned;

  final String? platform;
  final String? genre;

  /// Evitar jogos parecidos com o último que a pessoa jogou.
  final bool vary;

  /// Só jogos em que a pessoa já mexeu.
  bool get onlyStarted => !groups.contains(DeckGroup.novos);

  /// O que está ligado e também vale para as sugestões do RAWG.
  List<String> get catalogLabels => [
    ?platform,
    ?genre,
    if (!vary) 'Sem variar',
  ];

  /// Tudo o que está ligado, para mostrar na tela.
  List<String> get labels => [
    if (groups.length < DeckGroup.values.length)
      for (final group in DeckGroup.values)
        if (groups.contains(group)) group.label,
    if (onlyStarted && lastPlayed != LastPlayed.qualquer) lastPlayed.label,
    if (owned != null) owned! ? 'Já tenho' : 'Não tenho',
    ...catalogLabels,
  ];

  bool matches(Game game, {DateTime? now}) {
    if (game.isUpcoming(now: now) || !_matchesExceptDate(game)) return false;
    final days = game.daysSincePlayed(now: now);
    // Sem registro não dá para afirmar há quanto tempo a pessoa parou, então o
    // jogo só aparece em "Qualquer".
    if (days == null) {
      return !onlyStarted || lastPlayed == LastPlayed.qualquer;
    }
    // Com 0 dias, só fica de fora quem já jogou hoje.
    return days > (onlyStarted ? lastPlayed.days : 0);
  }

  /// Jogos que ficaram de fora só por não terem registro da última vez.
  int countUndated(List<Game> games) {
    if (!onlyStarted || lastPlayed == LastPlayed.qualquer) return 0;
    return games
        .where((g) => g.lastPlayedAt == null && _matchesExceptDate(g))
        .length;
  }

  bool _matchesExceptDate(Game game) {
    // Quem já está em Próximos não precisa ser escolhido de novo.
    if (!groups.contains(DeckGroup.of(game)) || game.upNextAt != null) {
      return false;
    }
    if (owned != null && game.owned != owned) return false;
    if (genre != null && game.genre != genre) return false;
    return platform == null ||
        game.platform == platform ||
        game.platforms.contains(platform);
  }
}
