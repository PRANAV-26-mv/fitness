import 'package:flutter/material.dart';
import 'fitlife_tokens.dart';

class FitLifeTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: FitTokens.electricLime,
      onPrimary: FitTokens.darkBg,
      secondary: FitTokens.softViolet,
      onSecondary: Colors.white,
      surface: FitTokens.darkSurface,
      onSurface: FitTokens.textPrimaryDark,
      error: FitTokens.coralAlert,
      onError: FitTokens.darkBg,
      outline: FitTokens.darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: FitTokens.darkBg,
      cardColor: FitTokens.darkSurface,
      dividerColor: FitTokens.darkBorder,
      textTheme: _buildTextTheme(
        FitTokens.textPrimaryDark,
        FitTokens.textSecondaryDark,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: FitTokens.textPrimaryDark,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: FitTokens.darkSurface.withValues(alpha: 0.94),
        indicatorColor: FitTokens.electricLime.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? FitTokens.electricLime
                : FitTokens.textSecondaryDark,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? FitTokens.electricLime
                : FitTokens.textSecondaryDark,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FitTokens.darkSurfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FitTokens.r16),
          borderSide: const BorderSide(color: FitTokens.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FitTokens.r16),
          borderSide: const BorderSide(color: FitTokens.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FitTokens.r16),
          borderSide: const BorderSide(color: FitTokens.electricLime, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: FitTokens.s16,
          vertical: FitTokens.s16,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FitTokens.electricLime,
          foregroundColor: FitTokens.darkBg,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FitTokens.r16),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: FitTokens.textPrimaryDark,
          side: const BorderSide(color: FitTokens.darkBorder),
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FitTokens.r16),
          ),
        ),
      ),
    );
  }

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: FitTokens.electricLimeAccessible,
      onPrimary: Colors.white,
      secondary: FitTokens.softVioletLight,
      onSecondary: Colors.white,
      surface: FitTokens.lightSurface,
      onSurface: FitTokens.textPrimaryLight,
      error: FitTokens.coralAlert,
      onError: Colors.white,
      outline: FitTokens.lightBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: FitTokens.lightBg,
      cardColor: FitTokens.lightSurface,
      dividerColor: FitTokens.lightBorder,
      textTheme: _buildTextTheme(
        FitTokens.textPrimaryLight,
        FitTokens.textSecondaryLight,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: FitTokens.textPrimaryLight,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: FitTokens.lightSurface.withValues(alpha: 0.96),
        indicatorColor: FitTokens.electricLimeAccessible.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? FitTokens.electricLimeAccessible
                : FitTokens.textSecondaryLight,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? FitTokens.electricLimeAccessible
                : FitTokens.textSecondaryLight,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FitTokens.lightSurfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FitTokens.r16),
          borderSide: const BorderSide(color: FitTokens.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FitTokens.r16),
          borderSide: const BorderSide(color: FitTokens.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FitTokens.r16),
          borderSide: const BorderSide(
            color: FitTokens.electricLimeAccessible,
            width: 1.5,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: FitTokens.s16,
          vertical: FitTokens.s16,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FitTokens.darkBg,
          foregroundColor: FitTokens.electricLime,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FitTokens.r16),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: FitTokens.textPrimaryLight,
          side: const BorderSide(color: FitTokens.lightBorder),
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FitTokens.r16),
          ),
        ),
      ),
    );
  }

  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    return TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        color: primary,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: secondary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: secondary,
      ),
    );
  }
}
