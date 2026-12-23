import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/formatters.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/core/widgets/common.dart';
import 'package:nexplay/features/backup/backup.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum _Choice { save, restore }

/// Pergunta se é para salvar ou restaurar um backup, e faz.
Future<void> openBackup(BuildContext context) async {
  final choice = await showModalBottomSheet<_Choice>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: SectionLabel('Backup'),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 6, 24, 8),
              child: Text(
                'Um arquivo com seus jogos, status, notas, anotações e capas. Guarde no Drive ou onde preferir.',
                style: AppText.subtitle,
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: const Icon(Icons.save_alt_rounded),
              title: const Text('Salvar backup'),
              onTap: () => Navigator.of(context).pop(_Choice.save),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: const Icon(Icons.restore_rounded),
              title: const Text('Restaurar backup'),
              subtitle: const Text('Troca a biblioteca atual pela do arquivo'),
              onTap: () => Navigator.of(context).pop(_Choice.restore),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  return choice == _Choice.save ? _save(context) : _restore(context);
}

Future<void> _save(BuildContext context) async {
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

Future<void> _restore(BuildContext context) async {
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
