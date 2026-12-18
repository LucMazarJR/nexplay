import 'dart:convert';

import 'package:nexplay/features/library/models/game.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Onde a biblioteca é guardada. Ter uma interface facilita trocar a
/// implementação (por exemplo, por um banco de dados) e testar.
abstract interface class GameStore {
  Future<List<Game>> loadGames();
  Future<void> saveGames(List<Game> games);
  Future<List<SwipeSignal>> loadSignals();
  Future<void> saveSignals(List<SwipeSignal> signals);
}

/// Guarda tudo como JSON no SharedPreferences.
class PrefsGameStore implements GameStore {
  PrefsGameStore(this._prefs);

  final SharedPreferences _prefs;

  static const _gamesKey = 'library.games.v1';
  static const _signalsKey = 'discover.signals.v1';

  @override
  Future<List<Game>> loadGames() async {
    final raw = _prefs.getString(_gamesKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Game.fromJson(e as Map<String, dynamic>)).toList();
    } on FormatException {
      return [];
    }
  }

  @override
  Future<void> saveGames(List<Game> games) async {
    await _prefs.setString(
      _gamesKey,
      jsonEncode(games.map((g) => g.toJson()).toList()),
    );
  }

  @override
  Future<List<SwipeSignal>> loadSignals() async {
    final raw = _prefs.getString(_signalsKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => SwipeSignal.fromJson(e as Map<String, dynamic>))
          .toList();
    } on FormatException {
      return [];
    }
  }

  @override
  Future<void> saveSignals(List<SwipeSignal> signals) async {
    await _prefs.setString(
      _signalsKey,
      jsonEncode(signals.map((s) => s.toJson()).toList()),
    );
  }
}

/// Versão em memória, usada nos testes.
class MemoryGameStore implements GameStore {
  MemoryGameStore([List<Game>? games]) : games = [...?games];

  List<Game> games;
  List<SwipeSignal> signals = [];

  @override
  Future<List<Game>> loadGames() async => [...games];

  @override
  Future<void> saveGames(List<Game> games) async => this.games = [...games];

  @override
  Future<List<SwipeSignal>> loadSignals() async => [...signals];

  @override
  Future<void> saveSignals(List<SwipeSignal> signals) async =>
      this.signals = [...signals];
}
