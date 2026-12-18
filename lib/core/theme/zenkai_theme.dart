import 'package:flutter/material.dart';

/// Zenkai design tokens — see gui_planner/design-system/.
class ZenkaiColors {
  ZenkaiColors._();

  // Surfaces
  static const bgCanvas = Color(0xFF0B0C0F);
  static const bgObsidian = Color(0xFF07080A);
  static const surfaceSidebar = Color(0xFF0F1116);
  static const surfaceCard = Color(0xFF14171E);
  static const surfaceElevated = Color(0xFF1B1F28);
  static const surfaceModal = Color(0xFF212631);
  static const surfaceHover = Color(0x0FFFFFFF);
  static const surfacePressed = Color(0x1AFFFFFF);

  // Text ink
  static const textPrimary = Color(0xFFF4F5F7);
  static const textSecondary = Color(0xFF9CA3B4);
  static const textTertiary = Color(0xFF636B7E);
  static const textOnAccent = Color(0xFFFFFFFF);
  static const textOnLightCta = Color(0xFF0B0C0F);
  static const textSynopsis = Color(0xFFCDD2DF);

  // Accent — Torii Vermilion
  static const accentPrimary = Color(0xFFE64840);
  static const accentHover = Color(0xFFF05B54);
  static const accentPressed = Color(0xFFC93A33);
  static const accentText = Color(0xFFFF736B);
  static const accentSubtle = Color(0x24E64840);
  static const accentBorder = Color(0x73E64840);

  // Borders
  static const borderSubtle = Color(0x0FFFFFFF);
  static const borderDefault = Color(0x1CFFFFFF);
  static const borderStrong = Color(0x38FFFFFF);
  static const borderFocus = Color(0xD9F4F5F7);

  // Status
  static const success = Color(0xFF34C77B);
  static const successBg = Color(0x2434C77B);
  static const warning = Color(0xFFE5A93C);
  static const warningBg = Color(0x24E5A93C);
  static const error = Color(0xFFE55353);
  static const errorBg = Color(0x24E55353);
  static const info = Color(0xFF4D9EFF);
  static const infoBg = Color(0x244D9EFF);

  // Static per-theme surface accessors
  static Color canvas(bool oled) => oled ? const Color(0xFF000000) : bgCanvas;
  static Color sidebar(bool oled) => oled ? const Color(0xFF050608) : surfaceSidebar;
  static Color card(bool oled) => oled ? const Color(0xFF0D0F14) : surfaceCard;
}

class ZenkaiRadii {
  static const xs = 4.0;
  static const sm = 6.0;
  static const md = 8.0;
  static const lg = 12.0;
  static const xl = 16.0;
}

/// Typography helpers matching gui_planner/design-system/typography.md.
class ZText {
  static const display = 'PlusJakartaSans';
  static const sans = 'Inter';
  static const mono = 'JetBrainsMono';

  static const _tabular = [FontFeature.tabularFigures()];

  static TextStyle hero({bool compact = false}) => TextStyle(
        fontFamily: display,
        fontSize: compact ? 26 : 40,
        height: compact ? 1.12 : 1.08,
        letterSpacing: -0.025 * (compact ? 26 : 40),
        fontWeight: FontWeight.w700,
        color: ZenkaiColors.textPrimary,
      );

  static TextStyle h1({bool compact = false}) => TextStyle(
        fontFamily: display,
        fontSize: compact ? 22 : 28,
        height: compact ? 1.27 : 1.21,
        letterSpacing: -0.02 * (compact ? 22 : 28),
        fontWeight: FontWeight.w700,
        color: ZenkaiColors.textPrimary,
      );

  static TextStyle h2({bool compact = false}) => TextStyle(
        fontFamily: display,
        fontSize: compact ? 17 : 20,
        height: compact ? 1.33 : 1.30,
        letterSpacing: -0.015 * (compact ? 17 : 20),
        fontWeight: FontWeight.w600,
        color: ZenkaiColors.textPrimary,
      );

  static TextStyle h3() => const TextStyle(
        fontFamily: display,
        fontSize: 17,
        height: 1.29,
        letterSpacing: -0.01 * 17,
        fontWeight: FontWeight.w600,
        color: ZenkaiColors.textPrimary,
      );

  static TextStyle cardTitle({bool compact = false}) => TextStyle(
        fontFamily: sans,
        fontSize: compact ? 13 : 14,
        height: compact ? 1.35 : 1.36,
        fontWeight: FontWeight.w600,
        color: ZenkaiColors.textPrimary,
      );

  static const body = TextStyle(
    fontFamily: sans,
    fontSize: 14.5,
    height: 1.55,
    color: ZenkaiColors.textSecondary,
  );

  static const bodyStrong = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    height: 1.43,
    fontWeight: FontWeight.w500,
    color: ZenkaiColors.textPrimary,
  );

  static const meta = TextStyle(
    fontFamily: sans,
    fontSize: 12.5,
    height: 1.36,
    fontWeight: FontWeight.w500,
    color: ZenkaiColors.textSecondary,
    fontFeatures: _tabular,
  );

  static const caption = TextStyle(
    fontFamily: sans,
    fontSize: 11.5,
    height: 1.22,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.02 * 11.5,
    color: ZenkaiColors.textSecondary,
  );

  static const overline = TextStyle(
    fontFamily: sans,
    fontSize: 11,
    height: 1.27,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.08 * 11,
    color: ZenkaiColors.textSecondary,
  );

  static const monoStyle = TextStyle(
    fontFamily: mono,
    fontSize: 12,
    height: 1.33,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.01 * 12,
    color: ZenkaiColors.textPrimary,
    fontFeatures: _tabular,
  );
}

ThemeData buildZenkaiTheme() {
  const scheme = ColorScheme.dark(
    primary: ZenkaiColors.accentPrimary,
    onPrimary: ZenkaiColors.textOnAccent,
    secondary: ZenkaiColors.accentText,
    onSecondary: ZenkaiColors.textOnLightCta,
    surface: ZenkaiColors.bgCanvas,
    onSurface: ZenkaiColors.textPrimary,
    error: ZenkaiColors.error,
    onError: Colors.white,
    outline: ZenkaiColors.borderDefault,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: ZenkaiColors.bgCanvas,
    canvasColor: ZenkaiColors.bgCanvas,
    fontFamily: ZText.sans,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: ZenkaiColors.surfaceHover,
    dividerColor: ZenkaiColors.borderSubtle,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: ZenkaiColors.accentPrimary,
      selectionColor: ZenkaiColors.accentSubtle,
      selectionHandleColor: ZenkaiColors.accentPrimary,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(const Color(0x24FFFFFF)),
      thickness: WidgetStateProperty.all(8),
      radius: const Radius.circular(999),
      crossAxisMargin: 2,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceModal,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: ZenkaiColors.borderDefault),
      ),
      textStyle: const TextStyle(
        fontFamily: ZText.sans,
        fontSize: 12,
        color: ZenkaiColors.textPrimary,
      ),
      waitDuration: const Duration(milliseconds: 350),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: ZenkaiColors.surfaceModal,
      contentTextStyle: TextStyle(color: ZenkaiColors.textPrimary, fontSize: 13),
    ),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontFamily: ZText.sans, color: ZenkaiColors.textPrimary),
      bodyLarge: TextStyle(fontFamily: ZText.sans, color: ZenkaiColors.textPrimary),
      titleLarge: TextStyle(fontFamily: ZText.display, color: ZenkaiColors.textPrimary),
      headlineMedium: TextStyle(fontFamily: ZText.display, color: ZenkaiColors.textPrimary),
      displayLarge: TextStyle(fontFamily: ZText.display, color: ZenkaiColors.textPrimary),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ZenkaiColors.bgCanvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      foregroundColor: ZenkaiColors.textPrimary,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ZenkaiColors.surfaceModal,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
        side: const BorderSide(color: ZenkaiColors.borderDefault),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: ZenkaiColors.surfaceModal,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
    ),
  );
}
