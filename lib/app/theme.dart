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
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: c, width: w),
  );

  const shape = StadiumBorder();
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
    // Back arrows sit on the same white circle as the other buttons at the top of a page.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(color: Palette.surface, shape: BoxShape.circle),
        child: const Icon(Icons.arrow_back_rounded, size: 21, color: Palette.ink),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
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
        minimumSize: const Size(0, 54),
        shape: shape,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size(0, 54),
        side: const BorderSide(color: Palette.line),
        backgroundColor: Palette.surface,
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Palette.link, textStyle: buttonText),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
      contentTextStyle: Type.body.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    checkboxTheme: const CheckboxThemeData(
      shape: CircleBorder(),
      side: BorderSide(color: Palette.mute, width: 1.6),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: Type.heading.copyWith(fontSize: 19),
      contentTextStyle: Type.body.copyWith(color: Palette.graphite),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Palette.paper,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: Palette.edge,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    textTheme: const TextTheme(
      bodyMedium: Type.body,
      bodyLarge: Type.body,
      bodySmall: Type.small,
      // Dropdowns take this style, and should read like every other field.
      titleMedium: Type.body,
      titleLarge: Type.title,
    ),
  );
}
