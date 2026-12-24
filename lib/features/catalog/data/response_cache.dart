import 'dart:convert';
import 'dart:io';

import 'package:nexplay/core/stable_hash.dart';
import 'package:path/path.dart' as p;

/// Guarda respostas da internet em arquivos, um por pedido.
///
/// Fica na pasta de cache do app, que o Android esvazia quando falta espaço.
/// Qualquer erro de leitura ou gravação só faz o pedido ir à internet de novo.
class ResponseCache {
  ResponseCache(this._folder, {this.maxFiles = 300});

  final Directory _folder;

  /// Passou disso, os mais antigos são apagados.
  final int maxFiles;

  File _fileOf(String key) =>
      File(p.join(_folder.path, '${stableHash(key).toRadixString(16)}.gz'));

  Future<({String body, DateTime savedAt})?> read(String key) async {
    try {
      final file = _fileOf(key);
      if (!await file.exists()) return null;
      return (
        body: utf8.decode(gzip.decode(await file.readAsBytes())),
        savedAt: await file.lastModified(),
      );
    } on IOException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> write(String key, String body) async {
    try {
      await _folder.create(recursive: true);
      await _fileOf(key).writeAsBytes(gzip.encode(utf8.encode(body)));
      await _removeOldest();
    } on IOException {
      // Sem espaço, por exemplo. O cache só poupa pedidos, dá para seguir.
    }
  }

  Future<void> _removeOldest() async {
    final files = await _folder.list().where((e) => e is File).toList();
    if (files.length <= maxFiles) return;
    final dated = [
      for (final file in files) (file, (await file.stat()).modified),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    for (final (file, _) in dated.take(files.length - maxFiles)) {
      await file.delete();
    }
  }
}
