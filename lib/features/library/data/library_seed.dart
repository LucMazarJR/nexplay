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
    if (fresh?.rawgId == null || game.rawgId != null) return game;
    changed = true;
    return _withRawgData(game, fresh!);
  }).toList();
  if (changed) await store.saveGames(updated);
}

List<Game> parseSeed(String json, {DateTime? now}) {
  final start = now ?? DateTime.now();
  final items = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
  return [for (final item in items) _parseGame(item, start)];
}

/// Todos entram no mesmo instante, e a lista mostraria sempre a ordem da
/// planilha. Alguns segundos a menos para cada um embaralham de vez.
DateTime _shuffledMoment(String id, DateTime moment) =>
    moment.subtract(Duration(milliseconds: stableHash(id) % 60000));

Game _parseGame(Map<String, dynamic> item, DateTime now) {
  final owned = (item['platforms'] as List).cast<String>();
  final base = Game(
    id: item['id'] as String,
    name: item['name'] as String,
    status: GameStatus.fromName(item['status'] as String?),
    addedAt: _shuffledMoment(item['id'] as String, now),
    platform: owned.length == 1 ? owned.first : null,
    platforms: owned,
    notes: item['notes'] as String? ?? '',
    stores: (item['stores'] as List? ?? const []).cast<String>(),
    endless: item['endless'] as bool? ?? false,
    lastPlayedAt: item['recent'] == true ? now : null,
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
  releaseDate: rawg.releaseDate,
  comingSoon: rawg.comingSoon,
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
