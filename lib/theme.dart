import 'package:material_ui/material_ui.dart';

import 'theme/palette.dart';

ThemeData _makeTheme(Brightness mode) {
  final c = mode == Brightness.dark ? darkScheme : lightScheme;
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(9),
    borderSide: BorderSide(color: color, width: width),
  );
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(9));
  const buttonText = TextStyle(fontWeight: FontWeight.w700, fontSize: 14);
  return ThemeData(
    brightness: mode,
    extensions: [c],
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.surface,
    dividerColor: c.surfaceBorder,
    colorScheme: ColorScheme(
      brightness: mode,
      primary: c.accent,
      onPrimary: c.accentText,
      primaryContainer: c.accentDim,
      onPrimaryContainer: c.accent,
      secondary: c.accent,
      onSecondary: c.accentText,
      secondaryContainer: c.accentDim,
      onSecondaryContainer: c.accent,
      error: c.danger,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.textMuted,
      outline: c.surfaceBorder,
      outlineVariant: c.surfaceBorder,
      surfaceTint: Colors.transparent,
    ),
    textTheme: Typography.material2021().white
        .apply(bodyColor: c.text, displayColor: c.text)
        .copyWith(bodyMedium: TextStyle(color: c.text, fontSize: 14)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonShape, textStyle: buttonText),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: buttonShape, textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: buttonShape,
        textStyle: buttonText,
        side: BorderSide(color: c.surfaceBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.bg,
      isDense: true,
      labelStyle: TextStyle(color: c.textMuted),
      hintStyle: TextStyle(color: c.textFaint),
      helperStyle: TextStyle(color: c.textMuted, fontSize: 12),
      helperMaxLines: 4,
      errorMaxLines: 4,
      border: border(c.surfaceBorder),
      enabledBorder: border(c.surfaceBorder),
      focusedBorder: border(c.accent, 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.surfaceBorder),
      ),
      titleTextStyle: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.bg,
      showDragHandle: true,
      dragHandleColor: c.surfaceBorder,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

final darkTheme = _makeTheme(Brightness.dark);
final lightTheme = _makeTheme(Brightness.light);
