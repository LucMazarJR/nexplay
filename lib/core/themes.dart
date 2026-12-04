import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const Color _seed = Color(0xFF9B8CFF);
  static ColorScheme get _colorScheme => ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: .dark,
    dynamicSchemeVariant: .fidelity,
  );

  static ThemeData get appTheme => ThemeData(colorScheme: _colorScheme);
}
