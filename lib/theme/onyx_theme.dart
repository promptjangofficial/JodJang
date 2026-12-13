import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData onyxTheme([OnyxColors c = OnyxColors.onyx]) {
  // Anuphan covers Thai and Latin, and its digits are all equally wide, so
  // amounts line up without extra font features.
  TextStyle style(double size, double weight, double height, [Color? color]) =>
      TextStyle(
        fontFamily: 'Anuphan',
        fontSize: size,
        fontWeight: FontWeight.lerp(
          FontWeight.w100,
          FontWeight.w900,
          (weight - 100) / 800,
        ),
        fontVariations: [FontVariation('wght', weight)],
        height: height,
        letterSpacing: 0,
        color: color ?? c.text,
      );

  final text = TextTheme(
    displayLarge: style(54, 300, 1.1),
    headlineMedium: style(26, 500, 1.3),
    titleLarge: style(20, 500, 1.35),
    titleMedium: style(16, 500, 1.4),
    bodyLarge: style(16, 400, 1.5),
    bodyMedium: style(14, 400, 1.5),
    bodySmall: style(13, 400, 1.45, c.textSoft),
    labelLarge: style(15, 600, 1.3),
    labelMedium: style(12, 500, 1.3),
  );

  return ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Anuphan',
    scaffoldBackgroundColor: c.ground,
    canvasColor: c.ground,
    colorScheme: ColorScheme.dark(
      primary: c.light,
      onPrimary: c.ground,
      secondary: c.textSoft,
      onSecondary: c.ground,
      surface: c.ground,
      onSurface: c.text,
      error: c.expense,
      onError: c.ground,
    ),
    textTheme: text,
    splashFactory: InkSparkle.splashFactory,
    highlightColor: c.light.withValues(alpha: 0.04),
    splashColor: c.light.withValues(alpha: 0.08),
    extensions: [c],
  );
}
