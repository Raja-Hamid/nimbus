import 'package:flutter/material.dart';

abstract final class NimbusColors {
  /// The ground that everything below the landscape is set on.
  static const pine = Color(0xFF11312C);
  static const moss = Color(0xFF2C5A4B);
  static const sun = Color(0xFFFFCF5C);
  static const rain = Color(0xFFA6D8F5);
  static const dusk = Color(0xFFF08A63);
  static const frost = Color(0xFFF6FAF5);

  /// Secondary text on [pine].
  static const lichen = Color(0xFFAFC7BC);
}

/// Mona Sans at [weight] from 200 to 900 and [width] from 75 to 125.
TextStyle mona(
  double size, {
  double weight = 420,
  double width = 100,
  double? height,
  Color color = NimbusColors.frost,
}) => TextStyle(
  fontFamily: 'Mona Sans',
  fontSize: size,
  height: height,
  color: color,
  fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
);

/// Whether the device is set to avoid motion. iOS has its own setting for it.
bool prefersStillness(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    MediaQuery.reduceMotionOf(context);

final nimbusTheme = ThemeData(
  colorScheme: const ColorScheme.dark(
    surface: NimbusColors.pine,
    onSurface: NimbusColors.frost,
    primary: NimbusColors.sun,
    onPrimary: NimbusColors.pine,
  ),
  fontFamily: 'Mona Sans',
  scaffoldBackgroundColor: NimbusColors.pine,
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: NimbusColors.sun,
      foregroundColor: NimbusColors.pine,
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      textStyle: mona(16, weight: 620),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: NimbusColors.frost,
      minimumSize: const Size(48, 52),
      textStyle: mona(16, weight: 560),
    ),
  ),
  snackBarTheme: SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: NimbusColors.frost,
    contentTextStyle: mona(15, weight: 480, color: NimbusColors.pine),
  ),
);
