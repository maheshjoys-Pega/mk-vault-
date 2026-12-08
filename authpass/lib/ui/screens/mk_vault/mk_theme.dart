import 'package:flutter/material.dart';

/// MK Vault's locked theme: near black warm dark (OLED friendly) with a
/// gold / tan accent, Mali type. Locked by Mahesh on Dec 7, 2026 — see
/// ~/workspace/mk-vault-design/DESIGN.md.
class MkColors {
  static const Color background = Color(0xFF0B0906);
  static const Color panel = Color(0xFF17130C);
  static const Color panelLight = Color(0xFF1E1912);
  static const Color card = Color(0xFF1C1710);
  static const Color cardBorder = Color(0xFF2E2718);
  static const Color selected = Color(0xFF3A2C14);
  static const Color selectedBorder = Color(0xFF8A6A2B);
  static const Color gold = Color(0xFFE3A82B);
  static const Color goldLight = Color(0xFFF2C14E);
  static const Color goldDark = Color(0xFF9A6E1B);
  static const Color textPrimary = Color(0xFFF4ECDA);
  static const Color textMuted = Color(0xFFA79B84);
  static const Color danger = Color(0xFFE0654F);
  static const Color success = Color(0xFF7FB069);

  static const LinearGradient goldGradient = LinearGradient(
    colors: [goldLight, gold, goldDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData mkVaultTheme() {
  final base = ThemeData.dark();
  return base.copyWith(
    scaffoldBackgroundColor: MkColors.background,
    canvasColor: MkColors.background,
    cardColor: MkColors.card,
    dividerColor: MkColors.cardBorder,
    colorScheme: const ColorScheme.dark(
      primary: MkColors.gold,
      onPrimary: Color(0xFF1A1408),
      secondary: MkColors.goldLight,
      surface: MkColors.panel,
      onSurface: MkColors.textPrimary,
      error: MkColors.danger,
    ),
    textTheme: base.textTheme
        .apply(
          fontFamily: 'Mali',
          bodyColor: MkColors.textPrimary,
          displayColor: MkColors.textPrimary,
          // Mahesh (Dec 8, 2026): the whole app steps one size down, in
          // line with the minimal theme. Explicit font sizes in the MK
          // screens were scaled by the same factor.
          fontSizeFactor: 0.9,
        )
        .copyWith(
          // Mahesh's app rule: SemiBold body, Bold headings.
          bodyLarge: const TextStyle(fontWeight: FontWeight.w600),
          bodyMedium: const TextStyle(fontWeight: FontWeight.w600),
          bodySmall: const TextStyle(fontWeight: FontWeight.w600),
          titleLarge: const TextStyle(fontWeight: FontWeight.w700),
          titleMedium: const TextStyle(fontWeight: FontWeight.w700),
          titleSmall: const TextStyle(fontWeight: FontWeight.w700),
          headlineSmall: const TextStyle(fontWeight: FontWeight.w700),
        ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MkColors.panelLight,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: MkColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: MkColors.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: MkColors.gold),
      ),
      hintStyle: const TextStyle(color: MkColors.textMuted),
    ),
    iconTheme: const IconThemeData(color: MkColors.textMuted),
    // Compact density tightens buttons, chips and list tiles a step, so
    // the smaller type does not sit inside bulky containers.
    visualDensity: VisualDensity.compact,
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(MkColors.cardBorder),
    ),
  );
}
