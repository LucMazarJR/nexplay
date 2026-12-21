import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/themes.dart';
import 'package:nexplay/features/library/pages/game_library.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nexplay',
      theme: AppTheme.appTheme,
      themeMode: ThemeMode.dark,
      debugShowCheckedModeBanner: false,
      home: GameLibrary(),
    );
  }
}
