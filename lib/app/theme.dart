import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: Palette.ink,
    onPrimary: Colors.white,
    secondary: Palette.lime,
    onSecondary: Palette.ink,
    surface: Palette.surface,
    onSurface: Palette.ink,
    error: Palette.clay,
    outline: Palette.line,
  );

  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c, width: w),
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const buttonText = TextStyle(
    fontFamily: 'Inter',
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.paper,
    dividerTheme: const DividerThemeData(color: Palette.line, space: 1, thickness: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Palette.ink,
      titleTextStyle: Type.heading,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: Type.body.copyWith(color: Palette.mute),
      labelStyle: Type.small,
      floatingLabelStyle: Type.small.copyWith(color: Palette.ink),
      border: border(Palette.line),
      enabledBorder: border(Palette.line),
      focusedBorder: border(Palette.ink, 1.5),
      errorBorder: border(Palette.clay),
      focusedErrorBorder: border(Palette.clay, 1.5),
      errorStyle: Type.micro.copyWith(color: Palette.clay),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.lime,
        foregroundColor: Palette.ink,
        disabledBackgroundColor: Palette.line,
        disabledForegroundColor: Palette.mute,
        minimumSize: const Size(0, 50),
        shape: shape,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size(0, 50),
        side: const BorderSide(color: Palette.line),
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.ink,
        textStyle: buttonText.copyWith(
          fontWeight: FontWeight.w500,
          decoration: TextDecoration.underline,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
      contentTextStyle: Type.body.copyWith(color: Colors.white),
      shape: shape,
    ),
    textTheme: const TextTheme(
      bodyMedium: Type.body,
      bodyLarge: Type.body,
      bodySmall: Type.small,
      titleMedium: Type.heading,
      titleLarge: Type.title,
    ),
  );
}
