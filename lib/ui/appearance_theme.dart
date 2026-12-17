import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/appearance_controller.dart';

class AppearanceTheme {
  AppearanceTheme._();

  // ==========================================
  // RESPONSIVE DESIGN CONSTANTS
  // ==========================================

  static const double radius = 20;

  static const double desktopBreakpoint = 1024;

  static const double expandedSidebarWidth = 240;

  static const double collapsedSidebarWidth = 76;

  // ==========================================
  // RESOLVE APPEARANCE MODE
  // ==========================================

  static Brightness resolveBrightness(
    BuildContext context,
    AppearancePreferences preferences,
  ) {
    switch (preferences.mode) {
      case ThemeMode.light:
        return Brightness.light;

      case ThemeMode.dark:
        return Brightness.dark;

      case ThemeMode.system:
        return MediaQuery.platformBrightnessOf(context);
    }
  }

  // ==========================================
  // BUILD GLOBAL THEME
  // ==========================================

  static ThemeData build({
    required RoomRadarAccent accent,
    required Brightness brightness,
  }) {
    final dark = brightness == Brightness.dark;

    final scheme = ColorScheme.fromSeed(
      seedColor: accent.color,

      brightness: brightness,
    ).copyWith(surface: dark ? const Color(0xFF182235) : Colors.white);

    final background = dark
        ? const Color(0xFF0F172A)
        : Color.lerp(Colors.white, accent.color, 0.045)!;

    final base = ThemeData(
      useMaterial3: true,

      brightness: brightness,

      colorScheme: scheme,

      scaffoldBackgroundColor: background,
      canvasColor: scheme.surface,
    );

    // ========================================
    // POPPINS TYPOGRAPHY
    // ========================================

    final typography = base.textTheme.copyWith(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),

      headlineMedium: TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),

      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),

      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),

      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),

      bodyLarge: TextStyle(fontSize: 15, height: 1.5, color: scheme.onSurface),

      bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: scheme.onSurface),

      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.4,
        color: scheme.onSurfaceVariant,
      ),

      labelLarge: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );

    return base.copyWith(
      textTheme: GoogleFonts.poppinsTextTheme(typography),

      primaryTextTheme: GoogleFonts.poppinsTextTheme(base.primaryTextTheme),

      // ======================================
      // APPLICATION HEADER
      // ======================================
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,

        foregroundColor: scheme.onSurface,

        elevation: 0,

        surfaceTintColor: Colors.transparent,

        centerTitle: false,
      ),

      // ======================================
      // PROFESSIONAL CARDS
      // ======================================
      cardTheme: CardThemeData(
        color: scheme.surface,

        elevation: 0,

        surfaceTintColor: Colors.transparent,

        margin: const EdgeInsets.symmetric(vertical: 5),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),

          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),

      // ======================================
      // FILLED BUTTONS
      // ======================================
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,

          foregroundColor: scheme.onPrimary,

          minimumSize: const Size(0, 46),

          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),

          textStyle: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // ======================================
      // ELEVATED BUTTONS
      // ======================================
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,

          foregroundColor: scheme.onPrimary,

          elevation: 0,

          minimumSize: const Size(0, 46),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),

          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
      ),

      // ======================================
      // OUTLINED BUTTONS
      // ======================================
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,

          minimumSize: const Size(0, 46),

          side: BorderSide(color: scheme.outlineVariant),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),

          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w500),
        ),
      ),

      // ======================================
      // TEXT BUTTONS
      // ======================================
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,

          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
      ),

      // ======================================
      // TEXT INPUTS
      // ======================================
      inputDecorationTheme: InputDecorationTheme(
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        filled: true,

        fillColor: scheme.surface,

        contentPadding: const EdgeInsets.all(16),

        labelStyle: GoogleFonts.poppins(
          color: scheme.onSurfaceVariant,
          fontSize: 13,
        ),

        hintStyle: GoogleFonts.poppins(
          color: scheme.onSurfaceVariant,
          fontSize: 13,
        ),

        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),

        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),

          borderSide: BorderSide(color: scheme.outlineVariant),
        ),

        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),

          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),

        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),

          borderSide: BorderSide(color: scheme.error),
        ),

        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),

          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),

      // ======================================
      // MOBILE NAVIGATION
      // ======================================
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,

        surfaceTintColor: Colors.transparent,

        indicatorColor: scheme.primaryContainer,

        elevation: 0,

        height: 70,

        labelTextStyle: WidgetStatePropertyAll(
          GoogleFonts.poppins(
            fontSize: 11,

            fontWeight: FontWeight.w500,

            color: scheme.onSurface,
          ),
        ),
      ),

      // ======================================
      // DIVIDERS
      // ======================================
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,

        thickness: 1,

        space: 1,
      ),

      // ======================================
      // LOADING INDICATORS
      // ======================================
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),

      // ======================================
      // NOTIFICATION SNACKBARS
      // ======================================
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,

        backgroundColor: scheme.inverseSurface,

        contentTextStyle: GoogleFonts.poppins(
          color: scheme.onInverseSurface,
          fontSize: 13,
        ),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  // ==========================================
  // THEME FROM SAVED PREFERENCES
  // ==========================================

  static ThemeData fromPreferences(
    BuildContext context,
    AppearancePreferences preferences,
  ) {
    return build(
      accent: preferences.accent,

      brightness: resolveBrightness(context, preferences),
    );
  }

  // ==========================================
  // REUSABLE PANEL DECORATION
  // ==========================================

  static BoxDecoration panel(BuildContext context) {
    final theme = Theme.of(context);

    final scheme = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    return BoxDecoration(
      color: scheme.surface,

      borderRadius: BorderRadius.circular(radius),

      border: Border.all(color: scheme.outlineVariant),

      boxShadow: [
        if (!dark)
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.045),

            blurRadius: 20,

            offset: const Offset(0, 6),
          ),
      ],
    );
  }
}
