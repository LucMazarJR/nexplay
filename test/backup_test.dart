import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexplay/features/backup/backup.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:path/path.dart' as p;

import 'helpers.dart';

/// As telas de arquivo do Android, de mentira: guarda o que foi salvo e
/// devolve o mesmo na hora de abrir.
class _FakePicker extends FilePickerPlatform {
  Uint8List? file;
  String? name;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    file = bytes;
    name = fileName;
    return Uri.file('/backup.json');
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _FakeFile(file!);
}

final class _FakeFile extends PlatformFile {
  _FakeFile(this._bytes);

  final Uint8List _bytes;

  @override
  Future<Uint8List> readAsBytes() async => _bytes;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

void main() {
  Future<LibraryController> libraryWith(List<Game> games) async {
    final library = LibraryController(MemoryGameStore(games));
    await library.load();
    return library;
  }

  test('vai e volta com tudo, capa da galeria inclusive', () async {
    final folder = Directory.systemTemp.createTempSync('nexplay_backup');
    addTearDown(() => folder.deleteSync(recursive: true));
    final cover = File(p.join(folder.path, 'capa.jpg'))
      ..writeAsBytesSync([1, 2, 3]);

    final old = await libraryWith([
      testGame(
        'Hades',
        status: GameStatus.finalizado,
        rating: 5,
        stores: ['Steam'],
      ).copyWith(notes: 'final bom', coverPath: cover.path),
      testGame('Tunic').copyWith(coverPath: p.join(folder.path, 'sumiu.jpg')),
    ]);
    await old.recordSignal(
      SwipeSignal(
        gameName: 'Tunic',
        liked: true,
        source: 'fila',
        at: DateTime(2026, 12, 23),
      ),
    );
    final bytes = (await Backup.of(old)).toBytes();

    // Outro aparelho: as capas ficam em outra pasta.
    final covers = Directory(p.join(folder.path, 'novo', 'covers'));
    final restored = await libraryWith([testGame('Celeste')]);
    await Backup.fromBytes(bytes).restoreTo(restored, () async => covers);

    final [hades, tunic] = restored.games;
    expect(hades.rating, 5);
    expect(hades.stores, ['Steam']);
    expect(hades.notes, 'final bom');
    expect(p.dirname(hades.coverPath!), covers.path);
    expect(File(hades.coverPath!).readAsBytesSync(), [1, 2, 3]);
    expect(tunic.coverPath, isNull);
    expect(restored.signals.single.gameName, 'Tunic');
  });

  test('recusa arquivo que não é backup', () {
    for (final text in ['oi', '[]', '{}', '{"savedAt": "ontem"}']) {
      expect(
        () => Backup.fromBytes(utf8.encode(text)),
        throwsFormatException,
        reason: text,
      );
    }
  });

  testWidgets('salva, restaura com confirmação e desfaz', (tester) async {
    final picker = _FakePicker();
    FilePickerPlatform.instance = picker;
    final library = await pumpApp(tester, games: [testGame('Hades')]);

    await tester.tap(find.byTooltip('Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar backup'));
    await tester.pumpAndSettle();
    expect(find.text('Backup salvo com 1 jogo.'), findsOneWidget);
    expect(picker.name, matches(r'^nexplay-\d{4}-\d\d-\d\d\.json$'));

    await library.remove('hades');
    await library.add(testGame('Celeste'));
    await tester.pumpAndSettle();

    Future<void> restore() async {
      await tester.tap(find.byTooltip('Backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restaurar backup'));
      await tester.pumpAndSettle();
    }

    await restore();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(library.games.single.name, 'Celeste');

    await restore();
    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();
    expect(library.games.single.name, 'Hades');

    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(library.games.single.name, 'Celeste');

    picker.file = utf8.encode('outra coisa');
    await restore();
    expect(
      find.text('Esse arquivo não é um backup do Nexplay.'),
      findsOneWidget,
    );
  });
}
