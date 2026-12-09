import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const Color _seed = Color(0xFF9B8CFF);

  static ColorScheme get _colorScheme => ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: .dark,
    dynamicSchemeVariant: .fidelity,
    surface: Color(0xFF0f1014),
    onSurface: Color(0xFFf2f3f5),
  );

  static TextTheme _textTheme(TextTheme base) {
    return GoogleFonts.dmSansTextTheme(base).copyWith(
      headlineLarge: GoogleFonts.bricolageGrotesque(
        textStyle: base.headlineLarge,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
    );
  }

  static ThemeData get appTheme {
    final base = ThemeData(colorScheme: _colorScheme);
    return base.copyWith(textTheme: _textTheme(base.textTheme));
  }
}
