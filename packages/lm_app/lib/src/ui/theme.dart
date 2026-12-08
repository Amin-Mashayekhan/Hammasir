import 'package:flutter/material.dart';

/// The app's look: Material 3, one seed colour, the bundled Vazirmatn font
/// for both languages.
abstract final class AppTheme {
  static const Color seed = Color(0xFF00695C);

  /// The font is declared in this library's pubspec, so it is looked up
  /// under the library's name.
  static const String fontFamily = 'Vazirmatn';
  static const String fontPackage = 'lm_app';

  /// Widest a page of text and controls grows on a desktop or web window.
  static const double pageWidth = 560;

  static ThemeData of(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      package: fontPackage,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      cardTheme: CardThemeData(
        elevation: 2,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        surfaceTintColor: scheme.surfaceTint,
      ),
    );
  }
}
