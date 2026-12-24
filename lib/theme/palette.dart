import 'package:material_ui/material_ui.dart';

/// Canonical design tokens, mirroring the web app's src/theme/palette.ts.
/// Read them with `context.c`; do not hard-code these values elsewhere.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.sidebar,
    required this.bg,
    required this.surface,
    required this.surfaceHover,
    required this.surfaceBorder,
    required this.surfaceBorder2,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.accent,
    required this.accentHover,
    required this.accentDim,
    required this.accentText,
  });

  final Color sidebar, bg, surface, surfaceHover, surfaceBorder, surfaceBorder2;
  final Color text, textMuted, textFaint;
  final Color accent, accentHover, accentDim, accentText;

  Color get textDim => textMuted;
  Color get surfaceRaised => surfaceHover;

  // Status colors are shared by both schemes.
  Color get success => const Color(0xFF23C55E);
  Color get successDim => success.withValues(alpha: 0.12);
  Color get danger => const Color(0xFFEF4444);
  Color get dangerDim => danger.withValues(alpha: 0.12);
  Color get warning => const Color(0xFFF59E0B);
  Color get warningDim => warning.withValues(alpha: 0.12);
  Color get info => const Color(0xFF38BDF8);
  Color get infoDim => info.withValues(alpha: 0.12);
  Color get live => danger;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 || other == null ? this : other;
}

const darkScheme = Palette(
  sidebar: Color(0xFF14171D),
  bg: Color(0xFF101115),
  surface: Color(0xFF181B22),
  surfaceHover: Color(0xFF242934),
  surfaceBorder: Color(0xFF2D313A),
  surfaceBorder2: Color(0xFF2B2E36),
  text: Color(0xFFF7F8FE),
  textMuted: Color(0xFFA5AEBE),
  textFaint: Color(0xFF73798A),
  accent: Color(0xFF749AFF),
  accentHover: Color(0xFFA2B4FF),
  accentDim: Color(0xFF1E2A45),
  accentText: Color(0xFF101115),
);

const lightScheme = Palette(
  sidebar: Color(0xFFFFFFFF),
  bg: Color(0xFFF6F7FA),
  surface: Color(0xFFFFFFFF),
  surfaceHover: Color(0xFFF1F4FA),
  surfaceBorder: Color(0xFFDCE2EC),
  surfaceBorder2: Color(0xFFE6E9EF),
  text: Color(0xFF151927),
  textMuted: Color(0xFF596477),
  textFaint: Color(0xFF8B95AA),
  accent: Color(0xFF2250BF),
  accentHover: Color(0xFF1C47BA),
  accentDim: Color(0xFFE9EFFF),
  accentText: Color(0xFFFFFFFF),
);

extension PaletteContext on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
}
