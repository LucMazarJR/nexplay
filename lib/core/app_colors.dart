import 'package:material_ui/material_ui.dart';

/// Paleta do app, tirada do design (tema escuro).
abstract final class AppColors {
  // Fundos e superfícies
  static const Color background = Color(0xFF0F1014);
  static const Color surface = Color(0xFF181A20);
  static const Color surfaceHigh = Color(0xFF22252D);
  static const Color navBar = Color(0xFF15171C);

  // Bordas
  static const Color border = Color(0xFF2C3039);
  static const Color borderStrong = Color(0xFF3A3F4B);
  static const Color borderDashed = Color(0xFF4A4F5C);
  static const Color divider = Color(0xFF262931);

  // Texto
  static const Color text = Color(0xFFF2F3F5);
  static const Color textSoft = Color(0xFFE4E6EB);
  static const Color textBody = Color(0xFFD3D6DD);
  static const Color textMuted = Color(0xFFA3A8B4);
  static const Color textFaint = Color(0xFF8A8F9C);

  // Destaque (roxo)
  static const Color accent = Color(0xFF9B8CFF);
  static const Color onAccent = Color(0xFF15122B);
  static const Color accentSoft = Color(0xFFB8ADFF);
  static const Color accentText = Color(0xFFCFC7FF);
  static const Color accentMuted = Color(0xFFB5B0D6);
  static const Color accentContainer = Color(0xFF2E2A4D);
  static const Color accentSurface = Color(0xFF1F1C33);
  static const Color accentBorder = Color(0xFF3B3566);
  static const Color accentBorderStrong = Color(0xFF5B4FC7);

  // Nota
  static const Color star = Color(0xFFFFC857);
  static const Color starOff = Color(0xFF5A5F6B);

  // Status dos jogos
  static const Color statusNovo = Color(0xFF7FB2FF);
  static const Color statusJogando = Color(0xFFFFB547);
  static const Color statusContinuar = accentSoft;
  static const Color statusFinalizado = Color(0xFF6BD69C);
  static const Color statusLarguei = textFaint;

  static const Color danger = Color(0xFFFF8A80);
}
