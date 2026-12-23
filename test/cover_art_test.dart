import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/widgets/cover_art.dart';

/// Cria uma imagem do tamanho das que vêm do RAWG.
Future<File> _createImage(Directory folder, int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(const Color(0xFF336699), BlendMode.src);
  final image = await recorder.endRecording().toImage(width, height);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final file = File('${folder.path}/$width-$height.png');
  return file.writeAsBytes(bytes!.buffer.asUint8List());
}

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('nexplay_cover'));
  tearDown(() {
    imageCache.clear();
    imageCache.clearLiveImages();
    folder.deleteSync(recursive: true);
  });

  Future<void> pumpCovers(WidgetTester tester, List<Size> sizes, File file) {
    return tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            for (final size in sizes)
              Positioned(
                width: size.width,
                height: size.height,
                child: CoverArt(title: 'Hades', imagePath: file.path),
              ),
          ],
        ),
      ),
    );
  }

  /// Espera a leitura do arquivo, que acontece fora do relógio do teste.
  Future<void> waitForImages(WidgetTester tester) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (imageCache.pendingImageCount == 0) return;
    }
    fail('a imagem não carregou');
  }

  Size decodedSize(WidgetTester tester) {
    final image = tester.widget<RawImage>(find.byType(RawImage).last).image!;
    return Size(image.width.toDouble(), image.height.toDouble());
  }

  testWidgets('capa pequena decodifica uma versão reduzida', (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const box = Size(115, 155);

    for (final (width, height) in [(1920, 1080), (1000, 1500)]) {
      final file = await tester.runAsync(
        () => _createImage(folder, width, height),
      );
      await pumpCovers(tester, [box], file!);
      await waitForImages(tester);

      final decoded = decodedSize(tester);
      expect(decoded.longestSide, 1080);
      expect(decoded.aspectRatio, closeTo(width / height, 0.01));
      // Ainda sobra pixel para cobrir a capa inteira na densidade da tela.
      expect(decoded.width, greaterThanOrEqualTo(box.width * 3));
      expect(decoded.height, greaterThanOrEqualTo(box.height * 3));
    }
  });

  testWidgets('capa grande usa a imagem inteira', (tester) async {
    final file = await tester.runAsync(() => _createImage(folder, 1920, 1080));
    await pumpCovers(tester, [const Size(350, 450)], file!);
    await waitForImages(tester);

    expect(decodedSize(tester), const Size(1920, 1080));
  });

  testWidgets('capa grande mostra a reduzida enquanto carrega', (tester) async {
    final file = await tester.runAsync(() => _createImage(folder, 1920, 1080));
    const small = Size(115, 155);
    const large = Size(390, 200);
    await pumpCovers(tester, [small], file!);
    await waitForImages(tester);

    await pumpCovers(tester, [small, large], file);
    expect(find.text('Ha'), findsNothing, reason: 'nada de capa com iniciais');
    await waitForImages(tester);
    expect(decodedSize(tester), const Size(1920, 1080));
  });
}
