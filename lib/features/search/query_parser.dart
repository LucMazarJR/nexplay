import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_mappings.dart';
import 'package:nexplay/features/library/models/game.dart';

enum CriterionKind { platform, genre, tag, duration, status }

/// Um filtro entendido a partir da frase. Ex.: Plataforma = Switch.
@immutable
class Criterion {
  const Criterion(this.kind, this.label, this.value, this.display);

  final CriterionKind kind;

  /// Nome do filtro mostrado no chip ("Plataforma", "Clima"...).
  final String label;

  /// Valor usado na comparação ("Switch", "Relaxante", "curta"...).
  final String value;

  /// Valor mostrado no chip ("Switch", "tranquilo", "curta"...).
  final String display;

  @override
  bool operator ==(Object other) =>
      other is Criterion && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);

  @override
  String toString() => '$label: $display';
}

class _Rule {
  const _Rule(this.kind, this.label, this.value, this.display, this.patterns);

  final CriterionKind kind;
  final String label;
  final String value;
  final String display;
  final List<String> patterns;
}

const List<_Rule> _rules = [
  // Plataformas
  _Rule(CriterionKind.platform, 'Plataforma', 'Switch', 'Switch', [
    'switch',
    'nintendo',
  ]),
  _Rule(CriterionKind.platform, 'Plataforma', 'PC', 'PC', [
    'pc',
    'computador',
    'steam',
    'notebook',
  ]),
  _Rule(CriterionKind.platform, 'Plataforma', 'PlayStation', 'PlayStation', [
    r'ps ?[345]',
    'playstation',
    r'play ?[345]',
  ]),
  _Rule(CriterionKind.platform, 'Plataforma', 'Xbox', 'Xbox', ['xbox']),
  _Rule(CriterionKind.platform, 'Plataforma', 'Mobile', 'celular', [
    'celular',
    'mobile',
    'android',
    'iphone',
    'ios',
  ]),
  // Duração
  _Rule(CriterionKind.duration, 'Duração', 'curta', 'curta', [
    'curt[oa]s?',
    'curtinh[oa]s?',
    'rapid[oa]s?',
    'rapidinh[oa]s?',
    'poucas horas',
    'pouco tempo',
    'uma tarde',
  ]),
  _Rule(CriterionKind.duration, 'Duração', 'longa', 'longa', [
    'long[oa]s?',
    'muitas horas',
    'enorme',
    'pra durar',
  ]),
  // Clima e estilo (viram tags)
  _Rule(CriterionKind.tag, 'Clima', 'Relaxante', 'tranquilo', [
    'tranquil[oa]s?',
    'relaxante',
    'relaxar',
    'calm[oa]s?',
    'leve',
    'zen',
    'aconchegante',
    'cozy',
    'antes de dormir',
  ]),
  _Rule(CriterionKind.tag, 'Clima', 'Difícil', 'desafiador', [
    'dificil',
    'desafiador',
    'desafio',
    'hardcore',
  ]),
  _Rule(CriterionKind.tag, 'Clima', 'Terror', 'terror', [
    'terror',
    'medo',
    'assustador',
  ]),
  _Rule(CriterionKind.tag, 'Foco', 'História forte', 'história', [
    'historia',
    'narrativa',
    'enredo',
    'roteiro',
  ]),
  _Rule(CriterionKind.tag, 'Modo', 'Multiplayer', 'multiplayer', [
    'multiplayer',
    'amigos',
    'co-?op',
    'cooperativo',
    'online',
  ]),
  _Rule(CriterionKind.tag, 'Estilo', 'Mundo aberto', 'mundo aberto', [
    'mundo aberto',
    'open world',
  ]),
  _Rule(CriterionKind.tag, 'Estilo', 'Roguelike', 'roguelike', [
    'roguelike',
    'roguelite',
  ]),
  _Rule(CriterionKind.tag, 'Estilo', 'Metroidvania', 'metroidvania', [
    'metroidvania',
  ]),
  _Rule(CriterionKind.tag, 'Estilo', 'Pixel art', 'pixel art', [
    'pixel ?art',
    'pixel',
  ]),
  // Gêneros
  _Rule(CriterionKind.genre, 'Gênero', 'RPG', 'RPG', ['rpg', 'rpgs']),
  _Rule(CriterionKind.genre, 'Gênero', 'Ação', 'ação', ['acao']),
  _Rule(CriterionKind.genre, 'Gênero', 'Aventura', 'aventura', ['aventuras?']),
  _Rule(CriterionKind.genre, 'Gênero', 'Estratégia', 'estratégia', [
    'estrategia',
  ]),
  _Rule(CriterionKind.genre, 'Gênero', 'Simulação', 'simulação', [
    'simulacao',
    'simulador',
    'fazenda',
  ]),
  _Rule(CriterionKind.genre, 'Gênero', 'Puzzle', 'puzzle', [
    'puzzles?',
    'quebra-?cabecas?',
  ]),
  _Rule(CriterionKind.genre, 'Gênero', 'Plataforma', 'plataforma', [
    'jogo de plataforma',
    'plataforma 2d',
  ]),
  _Rule(CriterionKind.genre, 'Gênero', 'Corrida', 'corrida', ['corrida']),
  _Rule(CriterionKind.genre, 'Gênero', 'Luta', 'luta', ['luta']),
  _Rule(CriterionKind.genre, 'Gênero', 'Tiro', 'tiro', [
    'tiro',
    'fps',
    'shooter',
  ]),
  _Rule(CriterionKind.genre, 'Gênero', 'Esporte', 'esporte', [
    'esportes?',
    'futebol',
  ]),
  // Status na biblioteca
  _Rule(CriterionKind.status, 'Status', 'novo', 'na fila', [
    'nao comecei',
    'nunca joguei',
    'ainda nao joguei',
    'na fila',
    'da fila',
    'backlog',
  ]),
  _Rule(CriterionKind.status, 'Status', 'jogando', 'jogando', [
    'estou jogando',
    'to jogando',
    'continuar',
  ]),
  _Rule(CriterionKind.status, 'Status', 'finalizado', 'já zerei', [
    'zerei',
    'ja terminei',
    'rejogar',
    'jogar de novo',
  ]),
];

/// Minúsculas e sem acentos, para comparar sem se preocupar com digitação.
String normalize(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString();
}

/// Lê uma frase como "algo curto e tranquilo no Switch" e devolve os filtros.
List<Criterion> parseQuery(String text) {
  final normalized = normalize(text);
  final found = <Criterion>[];
  for (final rule in _rules) {
    final hit = rule.patterns.any(
      (pattern) =>
          RegExp('(?<![a-z0-9])(?:$pattern)(?![a-z0-9])').hasMatch(normalized),
    );
    final criterion = Criterion(
      rule.kind,
      rule.label,
      rule.value,
      rule.display,
    );
    if (hit && !found.contains(criterion)) found.add(criterion);
  }
  return found;
}

/// O jogo atende a esse filtro?
bool gameMatches(Game game, Criterion criterion) {
  switch (criterion.kind) {
    case CriterionKind.platform:
      return game.platform == criterion.value ||
          game.platforms.contains(criterion.value);
    case CriterionKind.genre:
      return game.genre == criterion.value;
    case CriterionKind.tag:
      final target = normalize(criterion.value);
      return game.tags.any((t) => normalize(t) == target);
    case CriterionKind.duration:
      final hours = game.playtimeHours;
      if (criterion.value == 'curta') {
        return game.tags.contains('Curto') || (hours != null && hours <= 12);
      }
      return hours != null && hours >= 30;
    case CriterionKind.status:
      return game.status.name == criterion.value;
  }
}

/// Um jogo da biblioteca e os filtros que ele atendeu.
typedef LibraryMatch = ({Game game, List<Criterion> matched});

/// Procura na biblioteca. Os que atendem a todos os filtros vêm primeiro.
List<LibraryMatch> searchLibrary(
  List<Game> games,
  List<Criterion> criteria, {
  String text = '',
}) {
  if (criteria.isEmpty) {
    final query = normalize(text.trim());
    if (query.isEmpty) return [];
    return [
      for (final game in games)
        if (normalize(game.name).contains(query))
          (game: game, matched: const <Criterion>[]),
    ];
  }

  final wantsStatus = criteria.any((c) => c.kind == CriterionKind.status);
  final results = <LibraryMatch>[];
  for (final game in games) {
    final matched = criteria.where((c) => gameMatches(game, c)).toList();
    if (matched.isEmpty) continue;
    // Um filtro de status é obrigatório: "na fila" não deve trazer jogos zerados.
    final statusOk = criteria
        .where((c) => c.kind == CriterionKind.status)
        .every((c) => matched.contains(c));
    if (!statusOk) continue;
    results.add((game: game, matched: matched));
  }

  // Mais filtros atendidos primeiro; jogos já zerados vão para o fim.
  int finishedLast(LibraryMatch m) =>
      !wantsStatus && m.game.status == GameStatus.finalizado ? 1 : 0;
  results.sort((a, b) {
    final byCount = b.matched.length.compareTo(a.matched.length);
    return byCount != 0 ? byCount : finishedLast(a).compareTo(finishedLast(b));
  });
  return results;
}

/// Filtros convertidos para a API do RAWG.
typedef RawgFilters = ({
  List<String> genres,
  List<String> tags,
  String? platform,
});

RawgFilters toRawgFilters(List<Criterion> criteria) {
  final genres = <String>[];
  final tags = <String>[];
  String? platform;
  for (final c in criteria) {
    switch (c.kind) {
      case CriterionKind.platform:
        platform ??= c.value;
      case CriterionKind.genre:
        final slug = RawgMappings.genreSlugFor(c.value);
        if (slug != null) genres.add(slug);
      case CriterionKind.tag:
        final slug = RawgMappings.tagSlugFor(c.value);
        if (slug != null) tags.add(slug);
      case CriterionKind.duration:
        if (c.value == 'curta') tags.add('short');
      case CriterionKind.status:
        break;
    }
  }
  return (genres: genres, tags: tags, platform: platform);
}
