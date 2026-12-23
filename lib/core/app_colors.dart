import 'package:material_ui/material_ui.dart';

/// Paleta do app (tema escuro). A interface é neutra: a cor vem das capas, e o
/// destaque fica só para ação principal e item selecionado.
abstract final class AppColors {
  // Fundos e superfícies
  static const Color background = Color(0xFF131416);
  static const Color surface = Color(0xFF1C1E21);
  static const Color surfaceHigh = Color(0xFF282B2F);
  static const Color navBar = Color(0xFF131416);

  // Bordas
  static const Color border = Color(0xFF2A2D31);
  static const Color borderStrong = Color(0xFF3D4146);
  static const Color borderDashed = Color(0xFF565A60);
  static const Color divider = Color(0xFF222428);

  // Texto
  static const Color text = Color(0xFFF1F1EF);
  static const Color textSoft = Color(0xFFDCDDDD);
  static const Color textBody = Color(0xFFC4C6C8);
  static const Color textMuted = Color(0xFF9FA2A6);
  static const Color textFaint = Color(0xFF8B8E93);

  // Destaque (laranja)
  static const Color accent = Color(0xFFFF6B45);
  static const Color onAccent = Color(0xFF1F0B04);
  static const Color accentSoft = Color(0xFFFF9274);
  static const Color accentText = Color(0xFFFFB39C);
  static const Color accentMuted = Color(0xFFC9A79C);
  static const Color accentContainer = Color(0xFF3A231C);
  static const Color accentSurface = Color(0xFF1C1E21);
  static const Color accentBorder = Color(0xFF2A2D31);
  static const Color accentBorderStrong = Color(0xFFFF6B45);

  // Nota
  static const Color star = Color(0xFFF2C14E);
  static const Color starOff = Color(0xFF5A5E64);

  // Status dos jogos
  static const Color statusNovo = Color(0xFF8FB8DE);
  static const Color statusJogando = Color(0xFFF2C14E);
  static const Color statusFinalizado = Color(0xFF7CC79A);

  static const Color danger = Color(0xFFF2777A);
}
