import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/features/backup/backup.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Salva a biblioteca em um arquivo, onde a pessoa escolher.
Future<void> saveBackup(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final backup = await Backup.of(LibraryScope.read(context));
  try {
    final saved = await FilePicker.saveFile(
      fileName: backup.fileName,
      bytes: backup.toBytes(),
      mimeType: 'application/json',
    );
    if (saved == null) return;
    _tell(messenger, 'Backup salvo com ${_count(backup)}.');
  } on PlatformException {
    _tell(messenger, 'Não foi possível salvar o backup.');
  }
}

/// Troca a biblioteca pela de um backup, depois de confirmar.
Future<void> restoreBackup(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final library = LibraryScope.read(context);
  final Backup backup;
  try {
    final file = await FilePicker.pickFile();
    if (file == null) return;
    backup = Backup.fromBytes(await file.readAsBytes());
  } on FormatException {
    _tell(messenger, 'Esse arquivo não é um backup do Nexplay.');
    return;
  } on Exception {
    _tell(messenger, 'Não foi possível abrir o arquivo.');
    return;
  }

  // Num app vazio, como num celular novo, não há o que perder.
  if (library.games.isNotEmpty) {
    if (!context.mounted || !await _confirm(context, backup, library)) return;
  }
  final (games, signals) = (library.games, library.signals);
  await backup.restoreTo(library, _coversFolder);
  _tell(
    messenger,
    'Biblioteca restaurada com ${_count(backup)}.',
    undo: games.isEmpty ? null : () => library.replaceAll(games, signals),
  );
}

Future<bool> _confirm(
  BuildContext context,
  Backup backup,
  LibraryController library,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Restaurar este backup?'),
      content: Text(
        'Ele é de ${formatShortDate(backup.savedAt)}, com ${_count(backup)}. '
        'O que está na biblioteca agora será trocado por ele.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Restaurar'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Mostra um aviso no lugar do anterior, sem esperar ele sair.
void _tell(
  ScaffoldMessengerState messenger,
  String text, {
  VoidCallback? undo,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        persist: false,
        action: undo == null
            ? null
            : SnackBarAction(label: 'Desfazer', onPressed: undo),
      ),
    );
}

Future<Directory> _coversFolder() async {
  final docs = await getApplicationDocumentsDirectory();
  return Directory(p.join(docs.path, 'covers'));
}

String _count(Backup backup) =>
    backup.games.length == 1 ? '1 jogo' : '${backup.games.length} jogos';
