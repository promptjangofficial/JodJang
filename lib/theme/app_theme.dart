import 'package:flutter/material.dart';

import 'tokens.dart';

/// Headings and amounts are in Mitr, whose round ends match the logo.
/// Everything else is in Prompt from the same foundry.
const _heading = 'Mitr';
const _body = 'Prompt';

ThemeData appTheme(AppColors c) {
  TextStyle style(
    String family,
    double size,
    FontWeight weight,
    double height, [
    Color? color,
  ]) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: 0,
    color: color ?? c.text,
  );

  const medium = FontWeight.w500;
  const regular = FontWeight.w400;
  final text = TextTheme(
    displayLarge: style(_heading, 46, medium, 1.15),
    headlineMedium: style(_heading, 25, medium, 1.3),
    titleLarge: style(_heading, 20, medium, 1.35),
    titleMedium: style(_heading, 16, medium, 1.4),
    bodyLarge: style(_body, 16, regular, 1.5),
    bodyMedium: style(_body, 14, regular, 1.5),
    bodySmall: style(_body, 13, regular, 1.45, c.textSoft),
    labelLarge: style(_body, 15, medium, 1.35),
    labelMedium: style(_body, 12, medium, 1.3),
  );
  final round = BorderRadius.circular(Corner.m);

  return ThemeData(
    brightness: c.dark ? Brightness.dark : Brightness.light,
    fontFamily: _body,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    colorScheme: ColorScheme(
      brightness: c.dark ? Brightness.dark : Brightness.light,
      primary: c.coral,
      onPrimary: c.onCoral,
      secondary: c.main,
      onSecondary: c.text,
      surface: c.bg,
      onSurface: c.text,
      onSurfaceVariant: c.textSoft,
      outline: c.border,
      outlineVariant: c.border,
      error: c.expense,
      onError: c.bg,
    ),
    textTheme: text,
    iconTheme: IconThemeData(color: c.text, size: 22),
    // Touches are answered by `Press`, in the style of promptjang.com.
    splashFactory: NoSplash.splashFactory,
    highlightColor: c.text.withValues(alpha: 0.04),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.surface,
      hintStyle: text.bodyLarge!.copyWith(color: c.textSoft),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.m,
        vertical: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: round,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: round,
        borderSide: BorderSide(color: c.coral, width: 2.5),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.coral,
      selectionColor: c.coral.withValues(alpha: 0.3),
      selectionHandleColor: c.coral,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.coralStrong,
        textStyle: text.labelLarge,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.main,
      contentTextStyle: text.bodyLarge!.copyWith(color: AppColors.night.text),
      actionTextColor: AppColors.night.coralStrong,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: round),
    ),
    dialogTheme: DialogThemeData(
      elevation: 0,
      backgroundColor: c.bg,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge!.copyWith(color: c.textSoft),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.l),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      elevation: 0,
      backgroundColor: c.bg,
      headerBackgroundColor: c.bg,
      headerForegroundColor: c.text,
      dividerColor: c.border,
    ),
    timePickerTheme: TimePickerThemeData(
      elevation: 0,
      backgroundColor: c.bg,
      dialBackgroundColor: c.surface,
      hourMinuteColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.coral : c.surface,
      ),
      hourMinuteTextColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.onCoral : c.text,
      ),
      entryModeIconColor: c.textSoft,
    ),
    extensions: [c],
  );
}
