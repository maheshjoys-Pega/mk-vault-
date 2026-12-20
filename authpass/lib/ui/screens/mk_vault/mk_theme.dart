import 'package:flutter/material.dart';

/// MK Vault's dual theme (Mahesh, Dec 8, 2026 — v1.1.6): a Dark theme
/// modelled on the Gemini design he picked, and a Light theme from the
/// approved "Clean Light Premium" proof. He chooses between them with
/// the Light / Dark toggle; the choice is stored in the app
/// preferences (AppData), never in the vault file, and Dark is the
/// default.
///
/// * Dark: deep warm near-black bronze surfaces (OLED friendly),
///   hairline warm borders, gold accents and a gold-gradient primary
///   button. Its spacing follows the Gemini reference he praised:
///   generous panel padding, clear gaps between the detail cards, a
///   relaxed field-row rhythm and breathing room around the OTP block.
/// * Light: warm off-white canvas (#F4F1EA), white panels, soft warm
///   shadows, dark text (#211C11), gold kept as the brand accent
///   (gold-gradient buttons, gold-tinted selection) in the deeper
///   shades that stay legible on white (darkened again in 1.1.8
///   until every text tone clears WCAG AA on light surfaces).
///
/// Typeface (Mahesh, Dec 8, 2026): Meta's Astryx design system names
/// Optimistic as its typeface; Optimistic is proprietary and not
/// freely bundleable, so the MK UI sets Segoe UI — the Windows system
/// UI font Meta's own products fall back to. SemiBold body, Bold
/// headings.
///
/// The component styling follows Astryx's design foundations, mapped
/// onto the gold identity (Astryx structure and rhythm, MK colours):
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

/// One complete MK palette. The two const instances below are the
/// whole theme story: every MK colour resolves through [MkColors],
/// which points at whichever palette is active.
class MkPalette {
  const MkPalette({
    required this.brightness,
    required this.background,
    required this.panel,
    required this.panelLight,
    required this.card,
    required this.cardBorder,
    required this.selected,
    required this.selectedBorder,
    required this.gold,
    required this.goldLight,
    required this.goldDark,
    required this.textPrimary,
    required this.textMuted,
    required this.danger,
    required this.success,
    required this.borderSubtle,
    required this.borderEmphasized,
    required this.borderControl,
    required this.hoverWash,
    required this.pressedWash,
    required this.focusWash,
    required this.goldGradient,
    required this.shadowLow,
    required this.shadowMed,
    required this.shadowHigh,
  });

  final Brightness brightness;

  /// The window canvas behind the panes.
  final Color background;

  /// Sidebar, detail panel and top bar surfaces.
  final Color panel;

  /// Raised surfaces: menus, dialogs, the open account's zone card.
  final Color panelLight;

  /// Item cards and the detail panel's field cards.
  final Color card;
  final Color cardBorder;

  /// Selection wash and its edge (the gold tint of both references).
  final Color selected;
  final Color selectedBorder;

  final Color gold;
  final Color goldLight;
  final Color goldDark;
  final Color textPrimary;
  final Color textMuted;
  final Color danger;
  final Color success;

  /// Border tiers, Astryx style: a subtle container edge, an
  /// emphasised edge, and the stronger control edge of fields.
  final Color borderSubtle;
  final Color borderEmphasized;
  final Color borderControl;

  /// State washes for hover / pressed / focus — the desktop reading
  /// of Astryx's inset state rings.
  final Color hoverWash;
  final Color pressedWash;
  final Color focusWash;

  final LinearGradient goldGradient;

  final List<BoxShadow> shadowLow;
  final List<BoxShadow> shadowMed;
  final List<BoxShadow> shadowHigh;

  /// The Gemini dark reference: warm bronze near-black, gold accent.
  static const MkPalette dark = MkPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0B0906),
    panel: Color(0xFF17130C),
    panelLight: Color(0xFF1E1912),
    card: Color(0xFF1C1710),
    cardBorder: Color(0xFF2E2718),
    selected: Color(0xFF3A2C14),
    selectedBorder: Color(0xFF8A6A2B),
    gold: Color(0xFFE3A82B),
    goldLight: Color(0xFFF2C14E),
    goldDark: Color(0xFF9A6E1B),
    textPrimary: Color(0xFFF4ECDA),
    textMuted: Color(0xFFA79B84),
    danger: Color(0xFFE0654F),
    success: Color(0xFF7FB069),
    borderSubtle: Color(0x1AF4ECDA),
    borderEmphasized: Color(0xFF4A3F28),
    borderControl: Color(0xFF7A6C52),
    hoverWash: Color(0x0AF4ECDA),
    pressedWash: Color(0x14F4ECDA),
    focusWash: Color(0x40E3A82B),
    goldGradient: LinearGradient(
      colors: [Color(0xFFF2C14E), Color(0xFFE3A82B), Color(0xFF9A6E1B)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    shadowLow: [
      BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 1)),
    ],
    shadowMed: [
      BoxShadow(color: Color(0x40000000), blurRadius: 16, offset: Offset(0, 4)),
      BoxShadow(color: Color(0x26000000), blurRadius: 6, offset: Offset(0, 1)),
    ],
    shadowHigh: [
      BoxShadow(
        color: Color(0x59000000),
        blurRadius: 32,
        offset: Offset(0, 12),
      ),
      BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3)),
    ],
  );

  /// The approved Clean Light Premium proof: warm off-white canvas,
  /// white panels, soft warm shadows, deeper gold for legibility.
  /// The 1.1.8 contrast pass darkened the light text tones until
  /// every one of them clears WCAG AA on all four light surfaces
  /// (4.5:1 for text, 3:1 for control edges): gold A87F24 to 856319,
  /// goldLight C39A35 to 8F6B18, success 5E9153 to 43703A, the
  /// selection edge C39A35 to 8F6B18 and the control border B6AD97
  /// to 9A8F74. Gold stays the accent for actions, focus and
  /// selection; it is simply deep enough to read as text now.
  static const MkPalette light = MkPalette(
    brightness: Brightness.light,
    background: Color(0xFFF4F1EA),
    panel: Color(0xFFFFFFFF),
    panelLight: Color(0xFFFAF8F3),
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFE7E1D2),
    selected: Color(0xFFFAF1DA),
    selectedBorder: Color(0xFF8F6B18),
    gold: Color(0xFF856319),
    goldLight: Color(0xFF8F6B18),
    goldDark: Color(0xFF6E5311),
    textPrimary: Color(0xFF211C11),
    textMuted: Color(0xFF6F6753),
    danger: Color(0xFFC93A26),
    success: Color(0xFF43703A),
    borderSubtle: Color(0x1A211C11),
    borderEmphasized: Color(0xFFD9CFB4),
    borderControl: Color(0xFF9A8F74),
    hoverWash: Color(0x0A211C11),
    pressedWash: Color(0x14211C11),
    focusWash: Color(0x40856319),
    goldGradient: LinearGradient(
      colors: [Color(0xFFEECF77), Color(0xFFC39A35), Color(0xFFBF942F)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    shadowLow: [
      BoxShadow(color: Color(0x0F544214), blurRadius: 6, offset: Offset(0, 1)),
    ],
    shadowMed: [
      BoxShadow(color: Color(0x1A544214), blurRadius: 16, offset: Offset(0, 4)),
      BoxShadow(color: Color(0x0F544214), blurRadius: 6, offset: Offset(0, 1)),
    ],
    shadowHigh: [
      BoxShadow(
        color: Color(0x1F544214),
        blurRadius: 34,
        offset: Offset(0, 14),
      ),
      BoxShadow(color: Color(0x14544214), blurRadius: 10, offset: Offset(0, 3)),
    ],
  );
}

/// The live colour access of every MK screen. Widgets read
/// `MkColors.gold` and friends exactly as before; the values follow
/// the palette the screens activate from the stored preference at
/// build time (see [applyBrightness]). Dark is the default.
class MkColors {
  static MkPalette _palette = MkPalette.dark;

  static MkPalette get palette => _palette;
  static bool get isLight => identical(_palette, MkPalette.light);

  /// Points every MK colour at the [light] or dark palette. Called by
  /// the MK screens at the top of their build, from the AppData theme
  /// preference, before [mkVaultTheme] is read.
  static void applyBrightness({required bool light}) {
    _palette = light ? MkPalette.light : MkPalette.dark;
  }

  static Color get background => _palette.background;
  static Color get panel => _palette.panel;
  static Color get panelLight => _palette.panelLight;
  static Color get card => _palette.card;
  static Color get cardBorder => _palette.cardBorder;
  static Color get selected => _palette.selected;
  static Color get selectedBorder => _palette.selectedBorder;
  static Color get gold => _palette.gold;
  static Color get goldLight => _palette.goldLight;
  static Color get goldDark => _palette.goldDark;
  static Color get textPrimary => _palette.textPrimary;
  static Color get textMuted => _palette.textMuted;
  static Color get danger => _palette.danger;
  static Color get success => _palette.success;
  static Color get borderSubtle => _palette.borderSubtle;
  static Color get borderEmphasized => _palette.borderEmphasized;
  static Color get borderControl => _palette.borderControl;
  static Color get hoverWash => _palette.hoverWash;
  static Color get pressedWash => _palette.pressedWash;
  static Color get focusWash => _palette.focusWash;
  static LinearGradient get goldGradient => _palette.goldGradient;

  /// The dark text that sits on gold surfaces in both themes.
  static const Color onGold = Color(0xFF1A1408);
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
/// for dialogs and modals. The values follow the active palette —
/// black shadows on dark, warm brown ones on light.
class MkShadows {
  static List<BoxShadow> get low => MkColors.palette.shadowLow;
  static List<BoxShadow> get med => MkColors.palette.shadowMed;
  static List<BoxShadow> get high => MkColors.palette.shadowHigh;
}

/// Motion tokens. Two bands meet here: Astryx's fast band
/// (--duration-fast, 175 ms) with its standard easing curve
/// (--ease-standard, cubic-bezier(0.24, 1, 0.4, 1)), which the state
/// washes run on, and the wider duration and easing scale of the
/// 1.1.7 motion system: instant 50, quick 150, normal 200,
/// moderate 300, deliberate 400, with enter, exit, move and spring
/// easings for arrivals, departures, repositioning and small pops.
/// Nothing in the UI runs longer than 600 ms.
///
/// Spatial motion honours the operating system's reduced motion
/// setting: [effective] collapses a duration to zero when the OS
/// asks for reduced motion, so entrances and swaps land on their
/// final state at once. Colour transitions are not spatial and
/// keep running.
class MkMotion {
  static const Duration instant = Duration(milliseconds: 50);
  static const Duration quick = Duration(milliseconds: 150);
  static const Duration fast = Duration(milliseconds: 175);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration moderate = Duration(milliseconds: 300);
  static const Duration deliberate = Duration(milliseconds: 400);

  static const Curve standard = Cubic(0.24, 1, 0.4, 1);
  static const Curve enter = Cubic(0, 0, 0.2, 1);
  static const Curve exit = Cubic(0.4, 0, 1, 1);
  static const Curve move = Cubic(0.4, 0, 0.2, 1);
  static const Curve spring = Cubic(0.34, 1.56, 0.64, 1);

  /// Whether the OS asks for reduced motion in [context].
  static bool reducedMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// [duration] as it should run in [context]: zero when the OS
  /// asks for reduced motion, so the change lands at once.
  static Duration effective(BuildContext context, Duration duration) =>
      reducedMotion(context) ? Duration.zero : duration;
}

const TextStyle _mkFontStyle = TextStyle(
  fontFamily: 'Segoe UI',
  fontFamilyFallback: ['Segoe UI Variable Text', 'Segoe UI Variable', 'Roboto'],
);

/// Scales every sized style in [theme] by 0.9 (Mahesh's one-size-down
/// app rule). Done style by style because TextTheme.apply asserts on
/// styles whose fontSize is null, which newer Flutter base themes have.
TextTheme _scaledTextTheme(TextTheme theme) {
  TextStyle? scale(TextStyle? style) => style?.fontSize == null
      ? style
      : style!.copyWith(fontSize: style.fontSize! * 0.9);
  return theme.copyWith(
    displayLarge: scale(theme.displayLarge),
    displayMedium: scale(theme.displayMedium),
    displaySmall: scale(theme.displaySmall),
    headlineLarge: scale(theme.headlineLarge),
    headlineMedium: scale(theme.headlineMedium),
    headlineSmall: scale(theme.headlineSmall),
    titleLarge: scale(theme.titleLarge),
    titleMedium: scale(theme.titleMedium),
    titleSmall: scale(theme.titleSmall),
    bodyLarge: scale(theme.bodyLarge),
    bodyMedium: scale(theme.bodyMedium),
    bodySmall: scale(theme.bodySmall),
    labelLarge: scale(theme.labelLarge),
    labelMedium: scale(theme.labelMedium),
    labelSmall: scale(theme.labelSmall),
  );
}

/// Activates the palette for [light] and returns the matching
/// [ThemeData]. The one entry point the MK screens use, so the static
/// palette and the widget theme can never disagree.
ThemeData mkVaultThemeFor({required bool light}) {
  MkColors.applyBrightness(light: light);
  return mkVaultTheme();
}

/// The MK ThemeData for the currently active palette (see
/// [MkColors.applyBrightness] / [mkVaultThemeFor]).
ThemeData mkVaultTheme() {
  final light = MkColors.isLight;
  final base = light ? ThemeData.light() : ThemeData.dark();
  return base.copyWith(
    scaffoldBackgroundColor: MkColors.background,
    canvasColor: MkColors.background,
    cardColor: MkColors.card,
    dividerColor: MkColors.cardBorder,
    // Astryx state washes for every ink response in the app.
    hoverColor: MkColors.hoverWash,
    splashColor: MkColors.pressedWash,
    highlightColor: MkColors.pressedWash,
    focusColor: MkColors.focusWash,
    colorScheme: ColorScheme(
      brightness: light ? Brightness.light : Brightness.dark,
      primary: MkColors.gold,
      onPrimary: MkColors.onGold,
      secondary: MkColors.goldLight,
      onSecondary: MkColors.onGold,
      surface: MkColors.panel,
      onSurface: MkColors.textPrimary,
      error: MkColors.danger,
      onError: Colors.white,
    ),
    textTheme: _scaledTextTheme(base.textTheme)
        .apply(
          // Segoe UI — Meta's Windows fallback for its Optimistic
          // typeface (see the note on MkPalette). Mali was removed from
          // the app at Mahesh's word on Dec 8, 2026.
          fontFamily: _mkFontStyle.fontFamily,
          fontFamilyFallback: _mkFontStyle.fontFamilyFallback,
          bodyColor: MkColors.textPrimary,
          displayColor: MkColors.textPrimary,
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
        borderSide: BorderSide(color: MkColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: BorderSide(color: MkColors.borderControl),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: BorderSide(color: MkColors.gold, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: BorderSide(color: MkColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MkRadius.inner),
        borderSide: BorderSide(color: MkColors.danger, width: 1.5),
      ),
      hintStyle: TextStyle(color: MkColors.textMuted),
      labelStyle: TextStyle(color: MkColors.textMuted),
      floatingLabelStyle: TextStyle(color: MkColors.goldLight),
    ),
    iconTheme: IconThemeData(color: MkColors.textMuted),
    // Compact density tightens buttons, chips and list tiles a step, so
    // the smaller type does not sit inside bulky containers.
    visualDensity: VisualDensity.compact,
    scrollbarTheme: ScrollbarThemeData(
      // The thumb takes the emphasised border tone, not the card
      // border, so it keeps visible contrast against the canvas in
      // both themes (a scrollbar nobody can see is a hidden control).
      thumbColor: WidgetStateProperty.all(MkColors.borderEmphasized),
      radius: const Radius.circular(MkRadius.full),
      thickness: WidgetStateProperty.all(6),
    ),
    // Route changes run the Material fade-forwards transition on
    // Windows: the new screen fades in over a small rise, the old
    // one fades out, on the motion scale (300 in, 200 out).
    pageTransitionsTheme: PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    // Text selection and the caret follow the gold accent in both
    // themes, so editing a field reads as one system with the rest.
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: MkColors.gold,
      selectionColor: MkColors.gold.withValues(alpha: light ? 0.25 : 0.35),
      selectionHandleColor: MkColors.gold,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: MkColors.gold,
      linearTrackColor: MkColors.cardBorder,
      circularTrackColor: MkColors.cardBorder,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? MkColors.gold
            : Colors.transparent,
      ),
      checkColor: WidgetStateProperty.all(MkColors.onGold),
      side: BorderSide(color: MkColors.borderControl),
    ),
    // Cards are container surfaces: container radius, flat (Astryx
    // resting surfaces carry a border, not a shadow).
    cardTheme: CardThemeData(
      color: MkColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MkRadius.container),
        side: BorderSide(color: MkColors.cardBorder),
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
        side: BorderSide(color: MkColors.cardBorder),
      ),
    ),
    // Menus and popovers: popover tone, element radius, shadow-med.
    popupMenuTheme: PopupMenuThemeData(
      color: MkColors.panelLight,
      elevation: 8,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MkRadius.element),
        side: BorderSide(color: MkColors.cardBorder),
      ),
      textStyle: TextStyle(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: const [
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
      labelStyle: TextStyle(
        color: MkColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: TextStyle(
        color: MkColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(color: MkColors.cardBorder),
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
        side: BorderSide(color: MkColors.cardBorder),
      ),
      contentTextStyle: TextStyle(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: const [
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
      textStyle: TextStyle(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: const [
          'Segoe UI Variable Text',
          'Segoe UI Variable',
          'Roboto',
        ],
        color: MkColors.textPrimary,
        fontSize: 11.5,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: MkColors.borderSubtle,
      thickness: 1,
      space: 1,
    ),
  );
}
