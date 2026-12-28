import 'package:material_ui/material_ui.dart';

/// Paleta semântica unificada que se adapta automaticamente ao tema Claro
/// e Escuro do sistema (OLED no escuro, Titânio/Porcelana limpo no claro).
class AppPalette {
  final bool isDark;
  final Color scaffold;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceSubtle;
  final Color border;
  final Color borderSubtle;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color errorBg;
  final Color errorBorder;
  final Color errorText;
  final Color codeBg;

  const AppPalette({
    required this.isDark,
    required this.scaffold,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceSubtle,
    required this.border,
    required this.borderSubtle,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.errorBg,
    required this.errorBorder,
    required this.errorText,
    required this.codeBg,
  });

  static AppPalette of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? dark : light;
  }

  static const dark = AppPalette(
    isDark: true,
    scaffold: Color(0xFF000000),
    surface: Color(0xFF0D1119),
    surfaceAlt: Color(0xFF141A25),
    surfaceSubtle: Color(0xFF0A0D14),
    border: Color(0x14FFFFFF),
    borderSubtle: Color(0x0FFFFFFF),
    divider: Color(0x10FFFFFF),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xB3FFFFFF),
    textMuted: Color(0x78FFFFFF),
    accent: Color(0xFFFF6B00),
    errorBg: Color(0xFF3A1820),
    errorBorder: Color(0xFF7F1D1D),
    errorText: Color(0xFFFCA5A5),
    codeBg: Color(0xFF070A0E),
  );

  static const light = AppPalette(
    isDark: false,
    scaffold: Color(0xFFF3F5F9),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEEF2F7),
    surfaceSubtle: Color(0xFFF8FAFC),
    border: Color(0x140F172A),
    borderSubtle: Color(0x0D0F172A),
    divider: Color(0x120F172A),
    textPrimary: Color(0xFF0B111D),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    accent: Color(0xFFE85D00),
    errorBg: Color(0xFFFEE2E2),
    errorBorder: Color(0xFFFCA5A5),
    errorText: Color(0xFF991B1B),
    codeBg: Color(0xFFF1F5F9),
  );

  static ThemeData buildLightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      scaffoldBackgroundColor: light.scaffold,
      colorScheme: ColorScheme.light(
        primary: light.accent,
        onPrimary: Colors.white,
        secondary: const Color(0xFF16A34A),
        surface: light.surface,
        surfaceContainerHighest: light.surfaceAlt,
        outline: const Color(0xFFCBD5E1),
      ),
      cardTheme: CardThemeData(
        color: light.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: light.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: light.surfaceAlt,
        selectedColor: light.accent.withValues(alpha: 0.16),
        side: BorderSide(color: light.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: light.textPrimary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: light.scaffold,
        foregroundColor: light.textPrimary,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: light.surface,
        indicatorColor: light.accent.withValues(alpha: 0.14),
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? light.accent : light.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: active ? light.accent : light.textMuted,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFFCBD5E1)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }

  static ThemeData buildDarkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: dark.scaffold,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFFF6B00),
        onPrimary: Colors.white,
        secondary: Color(0xFF22C55E),
        surface: Color(0xFF0D1119),
        surfaceContainerHighest: Color(0xFF151B26),
        outline: Color(0xFF1E2634),
      ),
      cardTheme: CardThemeData(
        color: dark.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: dark.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF121722),
        selectedColor: const Color(0x33FF6B00),
        side: BorderSide(color: dark.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF000000),
        foregroundColor: Color(0xFFF8FAFC),
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF07090E),
        indicatorColor: const Color(0x28FF6B00),
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active
                ? const Color(0xFFFF6B00)
                : Colors.white.withValues(alpha: 0.50),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: active
                ? const Color(0xFFFF6B00)
                : Colors.white.withValues(alpha: 0.50),
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFF283242)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }
}
