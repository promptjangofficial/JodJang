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
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.raised,
      hintStyle: text.bodyLarge!.copyWith(color: c.textSoft),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.m,
        vertical: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.light.withValues(alpha: 0.5)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.light,
      selectionColor: c.light.withValues(alpha: 0.25),
      selectionHandleColor: c.light,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: text.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.text,
        textStyle: text.labelLarge,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.raised,
      contentTextStyle: text.bodyLarge,
      actionTextColor: c.light,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.light.withValues(alpha: 0.16)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.raised,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge!.copyWith(color: c.textSoft),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: c.light.withValues(alpha: 0.16)),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.raised,
      headerBackgroundColor: c.raised,
      headerForegroundColor: c.text,
    ),
    extensions: [c],
  );
}
