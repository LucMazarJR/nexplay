import 'dart:convert';

import 'package:nexplay/core/stable_hash.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/models/game.dart';

/// Arquivo gerado por `tool/build_seed.py` a partir da planilha.
const seedAsset = 'assets/seed/library.json';

/// Coloca os jogos do seed no [store].
///
/// Com a biblioteca vazia, importa tudo. Se já houver jogos, só completa os que
/// vieram do seed: nada do que a pessoa mudou (status, nota, anotações...) é
/// perdido, e jogo removido não volta.
Future<void> applySeed(GameStore store, String json, {DateTime? now}) async {
  final seed = parseSeed(json, now: now);
  final current = await store.loadGames();
  if (current.isEmpty) return store.saveGames(seed);

  final byId = {for (final game in seed) game.id: game};
  var changed = false;
  final updated = current.map((game) {
    final fresh = byId[game.id];
    if (fresh == null) return game;
    final complete = _upgradeNotes(
      game.rawgId == null && fresh.rawgId != null
          ? _withRawgData(game, fresh)
          : game,
      fresh,
    );
    changed = changed || !identical(complete, game);
    return complete;
  }).toList();
  if (changed) await store.saveGames(updated);
}

/// A primeira versão do seed guardava nas anotações o que hoje tem campo
/// próprio ("Onde: Steam", "Jogo sem fim") e punha em Jogando tudo o que tinha
/// sido começado. A linha "Onde:" mostra que o jogo ainda está assim.
Game _upgradeNotes(Game game, Game fresh) {
  final lines = game.notes.split('\n');
  if (!lines.any((line) => line.startsWith('Onde: '))) return game;

  // O seed só tem data no que a pessoa acabou de jogar, e a planilha ainda não
  // sabia disso.
  final recent = fresh.lastPlayedAt != null;
  final imported = switch (fresh.status) {
    _ when recent => GameStatus.novo,
    GameStatus.continuar => GameStatus.jogando,
    GameStatus.finalizado when fresh.endless => GameStatus.jogando,
    _ => fresh.status,
  };
  // Com outro status, ou com data, é porque a pessoa já mexeu nele.
  final untouched = game.status == imported && game.lastPlayedAt == null;
  final notes = [
    for (final line in lines)
      if (!line.startsWith('Onde: ') && line != 'Jogo sem fim')
        line.startsWith('Falta: ') ? line.substring(7) : line,
  ].join('\n');
  return game.copyWith(
    addedAt: _shuffledMoment(game.id, game.addedAt),
    status: untouched ? fresh.status : null,
    lastPlayedAt: game.lastPlayedAt ?? fresh.lastPlayedAt,
    endless: fresh.endless,
    stores: fresh.stores,
    tags: {...fresh.tags, ...game.tags}.toList(),
    notes: notes.isEmpty ? fresh.notes : notes,
  );
}

List<Game> parseSeed(String json, {DateTime? now}) {
  final start = now ?? DateTime.now();
  final items = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
  return [
    for (final item in items)
      _parseGame(item, _shuffledMoment(item['id'] as String, start)),
  ];
}

/// Todos entram no mesmo instante, e a lista mostraria sempre a ordem da
/// planilha. Alguns segundos a menos para cada um embaralham de vez.
DateTime _shuffledMoment(String id, DateTime moment) =>
    moment.subtract(Duration(milliseconds: stableHash(id) % 60000));

Game _parseGame(Map<String, dynamic> item, DateTime addedAt) {
  final owned = (item['platforms'] as List).cast<String>();
  final base = Game(
    id: item['id'] as String,
    name: item['name'] as String,
    status: GameStatus.fromName(item['status'] as String?),
    addedAt: addedAt,
    platform: owned.length == 1 ? owned.first : null,
    platforms: owned,
    notes: item['notes'] as String? ?? '',
    stores: (item['stores'] as List? ?? const []).cast<String>(),
    endless: item['endless'] as bool? ?? false,
    lastPlayedAt: item['recent'] == true ? addedAt : null,
  );

  final rawg = item['rawg'] as Map<String, dynamic>?;
  if (rawg == null) return base;
  final catalog = RawgClient.parseGame(rawg).withDetails(
    description: rawg['description'] as String?,
    developer: rawg['developer'] as String?,
  );
  return _withRawgData(base, catalog.toGame(status: base.status));
}

/// [Game.copyWith] não troca o `rawgId`, por isso o jogo é montado aqui.
Game _withRawgData(Game game, Game rawg) => Game(
  id: game.id,
  name: rawg.name,
  status: game.status,
  addedAt: game.addedAt,
  genre: game.genre ?? rawg.genre,
  platform: game.platform,
  platforms: {...game.platforms, ...rawg.platforms}.toList(),
  tags: game.tags.isEmpty ? rawg.tags : game.tags,
  rating: game.rating,
  notes: game.notes,
  description: game.description ?? rawg.description,
  developer: game.developer ?? rawg.developer,
  releaseYear: game.releaseYear ?? rawg.releaseYear,
  coverUrl: game.coverUrl ?? rawg.coverUrl,
  coverPath: game.coverPath,
  rawgId: rawg.rawgId,
  playtimeHours: game.playtimeHours ?? rawg.playtimeHours,
  lastPlayedAt: game.lastPlayedAt,
  stores: game.stores,
  endless: game.endless,
  upNextAt: game.upNextAt,
  franchise: game.franchise,
  statusAt: game.statusAt,
);
