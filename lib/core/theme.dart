import 'package:flutter/material.dart';

/// The desktop app's visual tokens (see `src/theme.rs`), plus the mobile-only
/// translucent surfaces derived from them.
class AudiraColors {
  // Dark
  static const darkBg = Color(0xFF0C0A0E);
  static const darkSurface = Color(0xFF141118);
  static const darkSurfaceHigh = Color(0xFF1C1820);
  static const darkMenu = Color(0xFF26222A);
  static const darkCard = Color(0xFF1C1820);
  static const darkText = Color(0xFFF2F0F5);
  static const darkDim = Color(0xFFB2ACBA);
  static const darkFaint = Color(0xFF827C8C);
  static const darkLine = Color(0xFF2A2530);
  static const darkAccent = Color(0xFFFF3048);

  // Light
  static const lightBg = Color(0xFFF6F4F8);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHigh = Color(0xFFECE8F0);
  static const lightCard = Color(0xFFFCFBFD);
  static const lightText = Color(0xFF16141A);
  static const lightDim = Color(0xFF56525E);
  static const lightFaint = Color(0xFF6E6876);
  static const lightLine = Color(0xFFD8D3DE);
  static const lightAccent = Color(0xFFD81E36);
}

ThemeData buildAudiraTheme({required Brightness brightness, Color? accent}) {
  final isDark = brightness == Brightness.dark;
  final baseAccent =
      accent ?? (isDark ? AudiraColors.darkAccent : AudiraColors.lightAccent);
  final onAccent = _onColor(baseAccent);
  final bg = isDark ? AudiraColors.darkBg : AudiraColors.lightBg;
  final surface = isDark ? AudiraColors.darkSurface : AudiraColors.lightSurface;
  final surfaceHigh = isDark
      ? AudiraColors.darkSurfaceHigh
      : AudiraColors.lightSurfaceHigh;
  final text = isDark ? AudiraColors.darkText : AudiraColors.lightText;
  final dim = isDark ? AudiraColors.darkDim : AudiraColors.lightDim;
  final faint = isDark ? AudiraColors.darkFaint : AudiraColors.lightFaint;
  final line = isDark ? AudiraColors.darkLine : AudiraColors.lightLine;
  final menu = isDark ? AudiraColors.darkMenu : const Color(0xFFE7E2EC);
  // White primary pill (desktop's main action), dark text on it.
  final pillBg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF17151B);
  final pillFg = isDark ? const Color(0xFF0C0A0E) : const Color(0xFFF6F4F8);

  final scheme = ColorScheme(
    brightness: brightness,
    primary: baseAccent,
    onPrimary: onAccent,
    secondary: baseAccent,
    onSecondary: onAccent,
    error: isDark ? const Color(0xFFFF6B6B) : const Color(0xFFBA1A1A),
    onError: Colors.white,
    surface: bg,
    onSurface: text,
    onSurfaceVariant: dim,
    outline: line,
    outlineVariant: line,
    surfaceContainerLowest: bg,
    surfaceContainerLow: isDark
        ? const Color(0xFF100E14)
        : const Color(0xFFF1EDF4),
    surfaceContainer: surface,
    surfaceContainerHigh: surfaceHigh,
    surfaceContainerHighest: isDark
        ? const Color(0xFF2A2530)
        : const Color(0xFFE4DFEA),
    primaryContainer: _blend(baseAccent, bg, isDark ? 0.72 : 0.84),
    onPrimaryContainer: text,
    secondaryContainer: surfaceHigh,
    onSecondaryContainer: text,
    tertiary: baseAccent,
    onTertiary: onAccent,
    scrim: Colors.black,
    inverseSurface: text,
    onInverseSurface: bg,
    inversePrimary: baseAccent,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    cardColor: surfaceHigh,
    dividerColor: line,
  );

  final textTheme = base.textTheme
      .apply(bodyColor: text, displayColor: text, fontFamily: 'Inter')
      .copyWith(
        headlineLarge: base.textTheme.headlineLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
        ),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 22,
          letterSpacing: -0.4,
          color: text,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          letterSpacing: -0.1,
          color: text,
        ),
        titleSmall: base.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
          color: text,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(
          height: 1.4,
          fontSize: 15.5,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          height: 1.4,
          fontSize: 13.5,
          color: dim,
        ),
        bodySmall: base.textTheme.bodySmall?.copyWith(
          height: 1.35,
          fontSize: 12.5,
          color: dim,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        labelMedium: base.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
          color: text,
        ),
        labelSmall: base.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
          letterSpacing: 0.2,
          color: dim,
        ),
      );

  final pillShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(999),
  );

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge?.copyWith(color: text),
    ),
    cardTheme: CardThemeData(
      color: surfaceHigh,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: EdgeInsets.zero,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: dim,
      textColor: text,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      minLeadingWidth: 24,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? const Color(0xFF1A171F) : const Color(0xFFFFFFFF),
      hintStyle: TextStyle(color: faint, fontSize: 14),
      labelStyle: TextStyle(color: faint),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: baseAccent, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: pillBg,
        foregroundColor: pillFg,
        disabledBackgroundColor: pillBg.withValues(alpha: 0.16),
        disabledForegroundColor: pillFg.withValues(alpha: 0.45),
        shape: pillShape,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontFamily: 'Inter',
          fontSize: 14,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: isDark
            ? const Color(0xFF26222A)
            : const Color(0xFFE7E2EC),
        foregroundColor: text,
        side: BorderSide.none,
        shape: pillShape,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontFamily: 'Inter',
          fontSize: 14,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        foregroundColor: text,
        shape: pillShape,
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontFamily: 'Inter',
          fontSize: 14,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        iconSize: 22,
        foregroundColor: text,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: isDark
          ? const Color(0x14FFFFFF)
          : const Color(0x0F000000),
      selectedColor: isDark ? const Color(0x2EFFFFFF) : const Color(0x24000000),
      side: BorderSide.none,
      showCheckmark: false,
      labelStyle: TextStyle(
        color: text,
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
        fontSize: 13.5,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: isDark
          ? const Color(0xFF2B2730)
          : const Color(0xFF2F2B33),
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontFamily: 'Inter',
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surfaceHigh,
      modalBackgroundColor: surfaceHigh,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: faint.withValues(alpha: 0.5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: menu,
      surfaceTintColor: Colors.transparent,
      textStyle: textTheme.bodyMedium?.copyWith(color: text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: baseAccent),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: baseAccent,
      inactiveTrackColor: isDark
          ? const Color(0x24FFFFFF)
          : const Color(0x22000000),
      thumbColor: isDark ? Colors.white : baseAccent,
      overlayColor: baseAccent.withValues(alpha: 0.12),
      trackHeight: 3.5,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    tabBarTheme: TabBarThemeData(
      labelColor: text,
      unselectedLabelColor: faint,
      indicatorColor: baseAccent,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: Colors.transparent,
      labelStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        fontFamily: 'Inter',
        fontSize: 14,
      ),
      unselectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.w500,
        fontFamily: 'Inter',
        fontSize: 14,
      ),
    ),
  );
}

Color _onColor(Color bg) {
  return bg.computeLuminance() > 0.45 ? Colors.black : Colors.white;
}

Color _blend(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;
