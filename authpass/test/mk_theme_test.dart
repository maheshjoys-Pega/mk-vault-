import 'package:authpass/ui/screens/mk_vault/mk_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => MkColors.applyBrightness(light: false));

  test('dark is the default palette', () {
    expect(MkColors.isLight, isFalse);
    expect(MkColors.palette, same(MkPalette.dark));
    expect(MkColors.background, const Color(0xFF0B0906));
    expect(MkColors.textPrimary, const Color(0xFFF4ECDA));
  });

  test('light palette carries the approved proof colours', () {
    MkColors.applyBrightness(light: true);
    expect(MkColors.isLight, isTrue);
    expect(MkColors.palette, same(MkPalette.light));
    // The Clean Light Premium proof: warm off-white canvas, white
    // panels, dark text, deeper gold for legibility on white.
    expect(MkColors.background, const Color(0xFFF4F1EA));
    expect(MkColors.panel, const Color(0xFFFFFFFF));
    expect(MkColors.textPrimary, const Color(0xFF211C11));
    expect(MkColors.gold, const Color(0xFFA87F24));
    expect(MkColors.selected, const Color(0xFFFAF1DA));
    // The light background really is light, the dark one really dark.
    expect(MkColors.background.computeLuminance(), greaterThan(0.7));
    expect(MkColors.textPrimary.computeLuminance(), lessThan(0.1));
  });

  test('switching back restores the dark palette', () {
    MkColors.applyBrightness(light: true);
    MkColors.applyBrightness(light: false);
    expect(MkColors.isLight, isFalse);
    expect(MkColors.background.computeLuminance(), lessThan(0.05));
    expect(MkColors.textPrimary.computeLuminance(), greaterThan(0.7));
  });

  test('mkVaultThemeFor activates the palette it builds', () {
    final lightTheme = mkVaultThemeFor(light: true);
    expect(MkColors.isLight, isTrue);
    expect(lightTheme.brightness, Brightness.light);
    expect(lightTheme.scaffoldBackgroundColor, MkColors.background);

    final darkTheme = mkVaultThemeFor(light: false);
    expect(MkColors.isLight, isFalse);
    expect(darkTheme.brightness, Brightness.dark);
    expect(darkTheme.scaffoldBackgroundColor, MkColors.background);
  });
}
