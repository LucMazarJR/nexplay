import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/features/catalog/data/rawg_client.dart';
import 'package:nexplay/features/catalog/data/response_cache.dart';
import 'package:nexplay/features/home/home_shell.dart';
import 'package:nexplay/features/library/data/game_store.dart';
import 'package:nexplay/features/library/data/library_seed.dart';
import 'package:nexplay/features/library/data/library_view_store.dart';
import 'package:nexplay/features/library/state/library_controller.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // O app desenha atrás das barras do Android, que ficam sempre à vista.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  final prefs = await SharedPreferences.getInstance();
  final store = PrefsGameStore(prefs);
  // Ligado com --dart-define=SEED_LIBRARY=true (veja o README).
  if (const bool.fromEnvironment('SEED_LIBRARY')) {
    await applySeed(store, await rootBundle.loadString(seedAsset));
  }
  final library = LibraryController(store);
  await library.load();

  final cacheFolder = await getApplicationCacheDirectory();

  runApp(
    MyApp(
      library: library,
      catalog: RawgClient.fromEnvironment(
        cache: ResponseCache(Directory(p.join(cacheFolder.path, 'rawg'))),
      ),
      libraryView: LibraryViewStore(prefs),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.library,
    required this.catalog,
    this.libraryView,
  });

  final LibraryController library;
  final RawgClient catalog;

  /// Lembra a ordenação e os filtros da Biblioteca (opcional).
  final LibraryViewStore? libraryView;

  @override
  Widget build(BuildContext context) {
    return CatalogScope(
      client: catalog,
      child: LibraryScope(
        controller: library,
        child: MaterialApp(
          title: 'Nexplay',
          theme: AppTheme.appTheme,
          themeMode: ThemeMode.dark,
          debugShowCheckedModeBanner: false,
          // Textos do sistema (botão voltar, menus, campos) em português.
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: LibraryViewScope(store: libraryView, child: const HomeShell()),
        ),
      ),
    );
  }
}
