import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:path/path.dart' as p;

/// Uma cópia da biblioteca em um arquivo só, para guardar fora do app.
class Backup {
  const Backup({
    required this.savedAt,
    required this.games,
    this.signals = const [],
    this.covers = const {},
  });

  /// Copia o que está na biblioteca agora, com as capas vindas da galeria. As
  /// do RAWG são só um endereço e já vão junto com o jogo.
  static Future<Backup> of(LibraryController library) async {
    final covers = <String, Uint8List>{};
    for (final game in library.games) {
      if (game.coverPath case final path?) {
        try {
          covers[game.id] = await File(path).readAsBytes();
        } on FileSystemException {
          // A capa sumiu do aparelho: o jogo vai sem ela.
        }
      }
    }
    return Backup(
      savedAt: DateTime.now(),
      games: library.games,
      signals: library.signals,
      covers: covers,
    );
  }

  /// Lê um arquivo feito por [toBytes]. Lança [FormatException] se for outra
  /// coisa.
  factory Backup.fromBytes(Uint8List bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      return Backup(
        savedAt: DateTime.parse(json['savedAt'] as String),
        games: [
          for (final game in json['games'] as List)
            Game.fromJson(game as Map<String, dynamic>),
        ],
        signals: [
          for (final signal in json['signals'] as List)
            SwipeSignal.fromJson(signal as Map<String, dynamic>),
        ],
        covers: {
          for (final MapEntry(key: id, :value)
              in (json['covers'] as Map<String, dynamic>).entries)
            id: base64Decode(value as String),
        },
      );
    } on TypeError {
      // É um JSON, mas com outro conteúdo.
      throw const FormatException('Não é um backup do Nexplay.');
    }
  }

  final DateTime savedAt;
  final List<Game> games;
  final List<SwipeSignal> signals;

  /// Imagens das capas da galeria, por id do jogo.
  final Map<String, Uint8List> covers;

  String get fileName =>
      'nexplay-${savedAt.toIso8601String().substring(0, 10)}.json';

  Uint8List toBytes() => utf8.encode(
    jsonEncode({
      'savedAt': savedAt.toIso8601String(),
      'games': [for (final game in games) game.toJson()],
      'signals': [for (final signal in signals) signal.toJson()],
      'covers': covers.map((id, bytes) => MapEntry(id, base64Encode(bytes))),
    }),
  );

  /// Troca o que está na biblioteca pelo backup. [coversFolder] diz onde
  /// guardar as capas, e só é usado se houver alguma.
  Future<void> restoreTo(
    LibraryController library,
    Future<Directory> Function() coversFolder,
  ) async {
    final paths = <String, String>{};
    if (covers.isNotEmpty) {
      final folder = await coversFolder();
      await folder.create(recursive: true);
      for (final game in games) {
        final bytes = covers[game.id];
        if (bytes == null) continue;
        // Só o nome do arquivo: a pasta pode ser outra neste aparelho.
        final path = p.join(folder.path, p.basename(game.coverPath ?? game.id));
        await File(path).writeAsBytes(bytes);
        paths[game.id] = path;
      }
    }
    await library.replaceAll([
      for (final game in games)
        game.coverPath == null
            ? game
            : Game.fromJson({...game.toJson(), 'coverPath': paths[game.id]}),
    ], signals);
  }
}
