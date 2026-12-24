import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/models/game.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:nexplay/main.dart';

Game testGame(
  String name, {
  GameStatus status = GameStatus.novo,
  String? genre,
  String? platform,
  List<String> tags = const [],
  double? rating,
  int? playtimeHours,
  DateTime? addedAt,
  List<String> stores = const [],
  bool endless = false,
  int? releaseYear,
  int? rawgId,
}) {
  return Game(
    id: name.toLowerCase().replaceAll(' ', '-'),
    name: name,
    status: status,
    addedAt: addedAt ?? DateTime(2026, 9, 12),
    genre: genre,
    platform: platform,
    tags: tags,
    rating: rating,
    playtimeHours: playtimeHours,
    stores: stores,
    endless: endless,
    releaseYear: releaseYear,
    rawgId: rawgId,
  );
}

/// Abre os grupos da folha de filtros, que começam fechados.
Future<void> openFilterGroups(WidgetTester tester) async {
  final closed = find.descendant(
    of: find.byType(BottomSheet),
    matching: find.byIcon(Icons.expand_more_rounded),
  );
  for (var i = 0; i < 6 && closed.evaluate().isNotEmpty; i++) {
    await tester.ensureVisible(closed.first);
    await tester.tap(closed.first);
    await tester.pumpAndSettle();
  }
}

/// Abre o menu lateral da Biblioteca e toca em [item].
Future<void> openMenu(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

/// Monta o app com uma biblioteca em memória, em tamanho de celular.
Future<LibraryController> pumpApp(
  WidgetTester tester, {
  List<Game> games = const [],
  RawgClient? catalog,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final library = LibraryController(MemoryGameStore(games));
  await library.load();
  await tester.pumpWidget(
    MyApp(
      library: library,
      catalog: catalog ?? RawgClient(apiKey: ''),
    ),
  );
  await tester.pumpAndSettle();
  return library;
}

/// A fonte padrão dos testes é bem mais larga que as do app; com as de verdade
/// dá para saber se o texto cabe.
Future<void> loadAppFonts() async {
  for (final (family, files) in [
    ('DM Sans', ['DMSans-Regular', 'DMSans-SemiBold', 'DMSans-Bold']),
    ('Bricolage Grotesque', ['BricolageGrotesque-Bold']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    await loader.load();
  }
}
