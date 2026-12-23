import 'dart:math';

import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Uma série e os jogos dela que estão na biblioteca, do mais antigo para o
/// mais novo.
class Franchise {
  const Franchise({
    required this.key,
    required this.name,
    required this.games,
    required this.next,
  });

  /// O que os jogos têm em comum, sem acento nem maiúscula: "assassins creed".
  final String key;
  final String name;
  final List<Game> games;

  /// O da vez: o que está sendo jogado, o que está em Próximos ou, sem nenhum
  /// deles, o que aparece no Escolher. Nulo quando não sobrou nada para jogar.
  final Game? next;
}

/// Agrupa os jogos de uma mesma série ("Halo 2", "Halo: Reach"), para ela
/// ocupar um card só no baralho.
///
/// O grupo sai do nome do jogo. Quando o nome engana, a pessoa arruma no menu
/// Franquias, e o que ela disse ([Game.franchise]) vale mais.
class Franchises {
  Franchises(Iterable<Game> library) {
    final bases = {for (final game in library) _baseOf(game)};
    for (final game in library) {
      final base = _baseOf(game);
      // "resident evil village" entra em "resident evil", se houver um jogo só
      // com esse começo. Com uma palavra não vale: "Kingdom Come" não é da
      // série "Kingdom".
      var key = base;
      if (game.franchise == null) {
        final words = base.split(' ');
        for (var count = 2; count < words.length; count++) {
          final start = words.take(count).join(' ');
          if (bases.contains(start)) {
            key = start;
            break;
          }
        }
      }
      _keys[game.id] = key;
      (_members[key] ??= []).add(game);
    }
  }

  final Map<String, String> _keys = {};
  final Map<String, List<Game>> _members = {};

  /// Os jogos da mesma franquia, contando o próprio.
  List<Game> membersWith(Game game) => _members[_keys[game.id]] ?? [game];

  /// As que têm mais de um jogo ou que a pessoa criou, em ordem alfabética.
  late final List<Franchise> all = [
    for (final key in _members.keys)
      if (_isFranchise(key)) ?withKey(key),
  ]..sort((a, b) => withoutAccents(a.name).compareTo(withoutAccents(b.name)));

  /// A franquia do jogo. Nulo quando ele não faz parte de nenhuma.
  Franchise? of(Game game) {
    final key = _keys[game.id];
    return key != null && _isFranchise(key) ? withKey(key) : null;
  }

  Franchise? withKey(String key) {
    final games = _members[key];
    if (games == null) return null;
    return Franchise(
      key: key,
      name: _nameOf(key, games),
      games: [...games]..sort(_byRelease),
      next:
          games.where((g) => g.status == GameStatus.jogando).firstOrNull ??
          games.where((g) => g.upNextAt != null).firstOrNull ??
          onePerFranchise(games.where((g) => g.isPlayable)).firstOrNull,
    );
  }

  bool _isFranchise(String key) =>
      _members[key]!.length > 1 ||
      (_members[key]!.single.franchise ?? '').isNotEmpty;

  /// Deixa um jogo de cada franquia: o mais antigo que a pessoa nunca jogou ou,
  /// se já jogou todos, o mais antigo que ela quer continuar. Se um deles já está
  /// sendo jogado ou em Próximos, a vez da franquia já foi dada.
  List<Game> onePerFranchise(Iterable<Game> candidates) {
    final byKey = <String, List<Game>>{};
    for (final game in candidates) {
      (byKey[_keys[game.id] ?? game.id] ??= []).add(game);
    }
    return [
      for (final MapEntry(:key, value: games) in byKey.entries)
        if (!(_members[key] ?? const []).any(_isTaken))
          games.reduce((a, b) => _comesBefore(b, a) ? b : a),
    ];
  }

  static bool _isTaken(Game game) =>
      game.status == GameStatus.jogando || game.upNextAt != null;

  static bool _comesBefore(Game a, Game b) {
    final aNew = a.status == GameStatus.novo;
    if (aNew != (b.status == GameStatus.novo)) return aNew;
    return _byRelease(a, b) < 0;
  }

  /// Sem ano, vai para o fim.
  static int _byRelease(Game a, Game b) {
    final byYear = (a.releaseYear ?? 9999).compareTo(b.releaseYear ?? 9999);
    return byYear != 0 ? byYear : a.name.compareTo(b.name);
  }

  static final _subtitle = RegExp(r':| - | – |\(');
  static final _separators = RegExp(r"[^a-z0-9]+");
  static final _number = RegExp(r'^(\d+|[ivx]+)$');

  /// "Assassin's Creed IV: Black Flag" vira "assassins creed".
  static String _baseOf(Game game) {
    final typed = game.franchise?.trim();
    // A pessoa tirou o jogo da franquia: ele fica sozinho.
    if (typed != null) return typed.isEmpty ? _alone(game) : keyOf(typed);
    final words = _words(game.name.split(_subtitle).first);
    // O número fecha o nome da série, a não ser no começo ("7 Days to Die").
    final number = words.indexWhere(_number.hasMatch, min(1, words.length));
    final base = number < 0 ? words : words.take(number);
    // Nome sem letras latinas: cada jogo fica sozinho.
    return base.isEmpty ? _alone(game) : base.join(' ');
  }

  /// Chave só deste jogo. O "#" não existe nas outras, então não se confunde.
  static String _alone(Game game) => '#${game.id}';

  /// A chave de uma franquia escrita pela pessoa.
  static String keyOf(String name) {
    final words = _words(name);
    return words.isEmpty ? name.trim().toLowerCase() : words.join(' ');
  }

  /// O nome para mostrar: o que a pessoa escreveu ou o começo do nome dos jogos,
  /// na grafia mais comum entre eles.
  static String _nameOf(String key, List<Game> games) {
    final counts = <String, int>{};
    for (final game in games) {
      final typed = game.franchise?.trim() ?? '';
      final name = typed.isNotEmpty ? typed : _startOf(game.name, key);
      if (name == null) continue;
      // O escrito pela pessoa ganha; o todo em maiúsculas perde.
      final weight = typed.isNotEmpty
          ? 1000
          : name == name.toUpperCase()
          ? 1
          : 10;
      counts[name] = (counts[name] ?? 0) + weight;
    }
    if (counts.isEmpty) return key;
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  /// O pedaço de [name] que virou a [key]: "Assassin's Creed", sem o "II".
  static String? _startOf(String name, String key) {
    final parts = name.split(' ');
    for (var count = 1; count <= parts.length; count++) {
      final start = parts.take(count).join(' ');
      if (_words(start).join(' ') == key) {
        return start.replaceFirst(RegExp(r'[\s:,–-]+$'), '');
      }
    }
    return null;
  }

  static List<String> _words(String text) =>
      withoutAccents(text)
          .replaceAll(RegExp("['’]"), '')
          .split(_separators)
          .where((word) => word.isNotEmpty)
          .toList();
}
