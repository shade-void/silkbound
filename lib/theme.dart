import 'package:flutter/material.dart';

/// Silkbound palette — black ground, chrome highlights.
class Silk {
  static const Color black = Color(0xFF08090B);
  static const Color panel = Color(0xFF121418);
  static const Color card = Color(0xFF1A1D22);
  static const Color line = Color(0xFF23262C);
  static const Color chrome = Color(0xFFC9CDD4);
  static const Color chromeDim = Color(0xFF6E747E);
  static const Color chromeBright = Color(0xFFEDEFF2);
  static const Color accent = Color(0xFF9AA6B8);

  /// Warm tone behind the page in the reader.
  static const Color paper = Color(0xFFEDE6D8);
}

ThemeData buildSilkboundTheme() {
  const scheme = ColorScheme.dark(
    surface: Silk.black,
    primary: Silk.chrome,
    secondary: Silk.accent,
    onSurface: Silk.chrome,
    onPrimary: Silk.black,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Silk.black,
    fontFamily: 'EBGaramond',
    appBarTheme: const AppBarTheme(
      backgroundColor: Silk.black,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: Silk.chrome),
      titleTextStyle: TextStyle(
        fontFamily: 'Cinzel',
        fontSize: 20,
        letterSpacing: 2.0,
        color: Silk.chromeBright,
      ),
    ),
    textTheme: const TextTheme(
      titleLarge: TextStyle(
        fontFamily: 'Cinzel',
        fontSize: 18,
        letterSpacing: 1.4,
        color: Silk.chromeBright,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Cinzel',
        fontSize: 14,
        letterSpacing: 1.2,
        color: Silk.chrome,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: Silk.chrome, height: 1.5),
      bodyMedium: TextStyle(fontSize: 14, color: Silk.chrome, height: 1.5),
      bodySmall: TextStyle(fontSize: 12, color: Silk.chromeDim),
    ),
    dividerTheme: const DividerThemeData(color: Silk.line, thickness: 1),
    iconTheme: const IconThemeData(color: Silk.chrome),
    dialogTheme: const DialogThemeData(backgroundColor: Silk.panel),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Silk.panel),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Silk.card,
      contentTextStyle: TextStyle(color: Silk.chrome, fontFamily: 'EBGaramond'),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      hintStyle: TextStyle(color: Silk.chromeDim),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Silk.line),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Silk.accent),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Silk.card,
      foregroundColor: Silk.chromeBright,
    ),
  );
}
