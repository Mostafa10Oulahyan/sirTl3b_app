import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../env/env.dart';
import 'tokens.dart';

class AppTheme {
  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    final baseText = Env.appEnv == 'test'
        ? base.textTheme
        : GoogleFonts.interTextTheme(base.textTheme);
    final textTheme = baseText.apply(
      bodyColor: AppColors.fg,
      displayColor: AppColors.fg,
    );

    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.ink,
      canvasColor: AppColors.ink,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.lime,
        onPrimary: AppColors.ink,
        secondary: AppColors.forest,
        onSecondary: AppColors.lime,
        surface: AppColors.surface,
        onSurface: AppColors.fg,
        error: AppColors.bad,
        onError: Colors.white,
        outline: AppColors.line,
      ),
      textTheme: textTheme,
      dividerColor: AppColors.line,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      iconTheme: const IconThemeData(color: AppColors.fg, size: 20),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.raised,
        contentTextStyle: TextStyle(color: AppColors.fg),
      ),
    );
  }
}
