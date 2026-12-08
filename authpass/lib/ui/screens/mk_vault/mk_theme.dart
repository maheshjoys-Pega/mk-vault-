import 'package:flutter/material.dart';

/// MK Vault's locked theme: near black warm dark (OLED friendly) with a
/// gold / tan accent. Locked by Mahesh on Dec 7, 2026 — see
/// ~/workspace/mk-vault-design/DESIGN.md.
///
/// Typeface (changed by Mahesh, Dec 8, 2026 — Mali is gone from apps):
/// Meta's Astryx design system names Optimistic as its typeface
/// (--font-family-body in Astryx resolves through the Optimistic stack).
/// Optimistic is Meta's proprietary font and is not freely bundleable, so
/// the MK UI sets Segoe UI — the Windows system UI font that Meta's own
/// products and the Optimistic stack fall back to on Windows. The weight
/// hierarchy is unchanged: SemiBold body, Bold headings.
///
/// The component styling follows Astryx's design foundations, mapped onto
/// the gold identity (Astryx structure and rhythm, MK colours):
/// * spacing on a 4 px grid whose gaps grow with the grouping level
///   (label to control 8, within a group 12–16, sections 24, page 32+);
/// * a role based radius scale — inner 8 for fields, element 12 for
///   buttons and tiles, container 16 for cards and dialogs;
/// * three elevation tiers (low / med / high) reserved for raised
///   surfaces — resting surfaces stay flat with a border;
/// * semantic type styles with Astryx line heights (body 1.43,
///   supporting text looser, headings tighter);
/// * a three tier border system: subtle container edges, an emphasised
///   edge, and a stronger control edge for fields;
/// * motion on Astryx's fast band (175 ms) with its standard easing.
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

  /// Astryx border tiers, warmed to the MK palette: --color-border in
  /// dark mode is white at 10% (the subtle container edge), then an
  /// emphasised edge, then --color-border-control — the stronger edge
  /// Astryx reserves for fields and controls.
  static const Color borderSubtle = Color(0x1AF4ECDA);
  static const Color borderEmphasized = Color(0xFF4A3F28);
  static const Color borderControl = Color(0xFF7A6C52);

  /// State washes for hover / pressed, the desktop reading of Astryx's
  /// inset state rings (--shadow-inset-hover / --shadow-inset-selected).
  static const Color hoverWash = Color(0x0AF4ECDA);
  static const Color pressedWash = Color(0x14F4ECDA);

  static const LinearGradient goldGradient = LinearGradient(
    colors: [goldLight, gold, goldDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Astryx spacing scale (--spacing-*): a 4 px base grid, with 2 px half
/// steps for optical work. The gap grows with each level of grouping —
/// space is the primary signal for how elements relate.
class MkSpacing {
  static const double s0_5 = 2;
  static const double s1 = 4;
  static const double s1_5 = 6;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s12 = 48;
}

/// Astryx radius scale (--radius-*), keyed by the role of the surface:
/// inner for input fields and small controls, element for buttons,
/// badges and tiles, container for cards, dialogs and sheets, page for
/// large surfaces, full for pills and circles.
class MkRadius {
  static const double inner = 8;
  static const double element = 12;
  static const double container = 16;
  static const double page = 32;
  static const double full = 999;
}

/// Astryx elevation tiers (--shadow-low / --shadow-med / --shadow-high).
/// Resting surfaces are flat with a border; shadows belong to raised
/// surfaces only: low for subtle lift, med for menus and popovers, high
/// for dialogs and modals.
class MkShadows {
  static const List<BoxShadow> low = [
    BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 1)),
  ];
  static const List<BoxShadow> med = [
    BoxShadow(color: Color(0x40000000), blurRadius: 16, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x26000000), blurRadius: 6, offset: Offset(0, 1)),
  ];
  static const List<BoxShadow> high = [
    BoxShadow(color: Color(0x59000000), blurRadius: 32, offset: Offset(0, 12)),
    BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3)),
  ];
}

/// Astryx motion tokens: micro-interactions run on the fast band
/// (--duration-fast, 175 ms) with the standard easing curve
/// (--ease-standard, cubic-bezier(0.24, 1, 0.4, 1)).
class MkMotion {
  static const Duration fast = Duration(milliseconds: 175);
  static const Curve standard = Cubic(0.24, 1, 0.4, 1);
}

const TextStyle _mkFontStyle = TextStyle(
  fontFamily: 'Segoe UI',
  fontFamilyFallback: ['Segoe UI Variable Text', 'Segoe UI Variable', 'Roboto'],
);

ThemeData mkVaultTheme() {
  final base = ThemeData.dark();
  return base.copyWith(
    scaffoldBackgroundColor: MkColors.background,
    canvasColor: MkColors.background,
    cardColor: MkColors.card,
    dividerColor: MkColors.cardBorder,
    // Astryx state washes for every ink response in the app.
    hoverColor: MkColors.hoverWash,
    splashColor: MkColors.pressedWash,
    highlightColor: MkColors.pressedWash,
    focusColor: const Color(0x40E3A82B),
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
          // Segoe UI — Meta's Windows fallback for its Optimistic
          // typeface (see the note on MkColors). Mali was removed from
          // the app at Mahesh's word on Dec 8, 2026.
          fontFamily: _mkFontStyle.fontFamily,
          fontFamilyFallback: _mkFontStyle.fontFamilyFallback,
          bodyColor: MkColors.textPrimary,
          displayColor: MkColors.textPrimary,
          // Mahesh (Dec 8, 2026): the whole app steps one size down, in
          // line with the minimal theme. Explicit font sizes in the MK
          // screens were scaled by the same factor.
          fontSizeFactor: 0.9,
        )
        .copyWith(
          // Mahesh's app rule: SemiBold body, Bold headings. Line
          // heights follow Astryx's semantic type styles: body text
          // 1.43, supporting (small) text looser, headings tighter.
          bodyLarge: const TextStyle(
            fontWeight: FontWeight.w600,
            height: 1.43,
          ),
          bodyMedium: const TextStyle(
            fontWeight: FontWeight.w600,
            height: 1.43,
          ),
          bodySmall: const TextStyle(fontWeight: FontWeight.w600, height: 1.5),
          titleLarge: const TextStyle(
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
          titleMedium: const TextStyle(
            fontWeight: FontWeight.w700,
            height: 1.4,
          ),
          titleSmall: const TextStyle(
            fontWeight: FontWeight.w700,
            height: 1.4,
          ),
          headlineSmall: const TextStyle(
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
          labelLarge: const TextStyle(fontWeight: FontWeight.w600),
          labelMedium: const TextStyle(fontWeight: FontWeight.w600),
          labelSmall: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
    // Astryx input pattern: fields take the inner radius and the strong
    // control border; focus answers with a gold edge one step heavier.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MkColors.panelLight,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: MkSpacing.s3,
        vertical: 10,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: const BorderSide(color: MkColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: const BorderSide(color: MkColors.borderControl),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: const BorderSide(color: MkColors.gold, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: const BorderSide(color: MkColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: const BorderSide(color: MkColors.danger, width: 1.5),
      ),
      hintStyle: const TextStyle(color: MkColors.textMuted),
      labelStyle: const TextStyle(color: MkColors.textMuted),
      floatingLabelStyle: const TextStyle(color: MkColors.goldLight),
    ),
    iconTheme: const IconThemeData(color: MkColors.textMuted),
    // Compact density tightens buttons, chips and list tiles a step, so
    // the smaller type does not sit inside bulky containers.
    visualDensity: VisualDensity.compact,
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(MkColors.cardBorder),
      radius: const Radius.circular(MkRadius.full),
      thickness: WidgetStateProperty.all(6),
    ),
    // Cards are container surfaces: container radius, flat (Astryx
    // resting surfaces carry a border, not a shadow).
    cardTheme: CardThemeData(
      color: MkColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MkRadius.container),
        side: const BorderSide(color: MkColors.cardBorder),
      ),
    ),
    // Dialogs are the highest surface: popover tone, container radius,
    // shadow-high elevation.
    dialogTheme: DialogThemeData(
      backgroundColor: MkColors.panelLight,
      surfaceTintColor: Colors.transparent,
      elevation: 24,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MkRadius.container),
        side: const BorderSide(color: MkColors.cardBorder),
      ),
    ),
    // Menus and popovers: popover tone, element radius, shadow-med.
    popupMenuTheme: PopupMenuThemeData(
      color: MkColors.panelLight,
      elevation: 8,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MkRadius.element),
        side: const BorderSide(color: MkColors.cardBorder),
      ),
      textStyle: const TextStyle(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: [
          'Segoe UI Variable Text',
          'Segoe UI Variable',
          'Roboto',
        ],
        color: MkColors.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    ),
    // Astryx button hierarchy at the element radius, on the size scale
    // (lg control height 36, spacing-4 horizontal padding).
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MkRadius.element),
        ),
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: MkSpacing.s4),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MkRadius.element),
        ),
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: MkSpacing.s4),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: MkColors.gold,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MkRadius.element),
        ),
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: MkSpacing.s3),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: MkColors.textMuted,
        hoverColor: MkColors.hoverWash,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MkRadius.element),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: MkColors.panelLight,
      selectedColor: MkColors.selected,
      checkmarkColor: MkColors.goldLight,
      labelStyle: const TextStyle(
        color: MkColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: const TextStyle(
        color: MkColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      side: const BorderSide(color: MkColors.cardBorder),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MkRadius.element),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: MkColors.panelLight,
      elevation: 6,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MkRadius.element),
        side: const BorderSide(color: MkColors.cardBorder),
      ),
      contentTextStyle: const TextStyle(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: [
          'Segoe UI Variable Text',
          'Segoe UI Variable',
          'Roboto',
        ],
        color: MkColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      actionTextColor: MkColors.goldLight,
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 500),
      decoration: BoxDecoration(
        color: MkColors.panelLight,
        borderRadius: BorderRadius.circular(MkRadius.inner),
        border: Border.all(color: MkColors.cardBorder),
      ),
      textStyle: const TextStyle(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: [
          'Segoe UI Variable Text',
          'Segoe UI Variable',
          'Roboto',
        ],
        color: MkColors.textPrimary,
        fontSize: 11.5,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: MkColors.borderSubtle,
      thickness: 1,
      space: 1,
    ),
  );
}
