import 'dart:math';

import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Agrupa os jogos de uma mesma série ("Halo 2", "Halo: Reach"), para ela
/// ocupar um card só no baralho.
///
/// O grupo sai do nome do jogo. Quando o nome engana, a pessoa escreve a
/// franquia certa no formulário ([Game.franchise]).
class Franchises {
  Franchises(Iterable<Game> library) {
    final bases = {for (final game in library) _baseOf(game)};
    for (final game in library) {
      final base = _baseOf(game);
      // "resident evil village" entra em "resident evil", se houver um jogo só
      // com esse começo. Com uma palavra não vale: "Kingdom Come" não é da
      // série "Kingdom".
      var key = base;
      for (var words = 2; words < base.split(' ').length; words++) {
        final start = base.split(' ').take(words).join(' ');
        if (bases.contains(start)) {
          key = start;
          break;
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
    final byYear = (a.releaseYear ?? 9999).compareTo(b.releaseYear ?? 9999);
    if (byYear != 0) return byYear < 0;
    return a.name.compareTo(b.name) < 0;
  }

  static final _subtitle = RegExp(r':| - | – |\(');
  static final _separators = RegExp(r"[^a-z0-9]+");
  static final _number = RegExp(r'^(\d+|[ivx]+)$');

  /// "Assassin's Creed IV: Black Flag" vira "assassins creed".
  static String _baseOf(Game game) {
    final typed = game.franchise?.trim() ?? '';
    if (typed.isNotEmpty) return _words(typed).join(' ');
    final words = _words(game.name.split(_subtitle).first);
    // O número fecha o nome da série, a não ser no começo ("7 Days to Die").
    final number = words.indexWhere(_number.hasMatch, min(1, words.length));
    final base = number < 0 ? words : words.take(number);
    // Nome sem letras latinas: cada jogo fica sozinho.
    return base.isEmpty ? game.id : base.join(' ');
  }

  static List<String> _words(String text) =>
      withoutAccents(text)
          .replaceAll(RegExp("['’]"), '')
          .split(_separators)
          .where((word) => word.isNotEmpty)
          .toList();
}
