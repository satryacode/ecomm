import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('the palette holds the approved values', () {
    expect(AppColors.accent, const Color(0xFFC6F24E));
    expect(AppColors.onAccent, const Color(0xFF16200C));
    expect(AppColors.sidebar, const Color(0xFF0F1511));
    expect(AppColors.page, const Color(0xFFEEF1EC));
    expect(AppColors.card, const Color(0xFFFFFFFF));
    expect(AppColors.text, const Color(0xFF121712));
    expect(AppColors.textSecondary, const Color(0xFF6B7A66));
    expect(AppColors.warning, const Color(0xFFB8701C));
    expect(AppColors.danger, const Color(0xFFA4544F));
  });

  test('the theme is built from the palette', () {
    final theme = buildAppTheme();

    expect(theme.scaffoldBackgroundColor, AppColors.page);
    expect(theme.colorScheme.primary, AppColors.accent);
    expect(theme.colorScheme.onPrimary, AppColors.onAccent);
    expect(theme.cardTheme.color, AppColors.card);
  });

  test('cards are rounded by 14 and controls by 10', () {
    final theme = buildAppTheme();
    RoundedRectangleBorder rounded(double radius) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

    expect(theme.cardTheme.shape, rounded(14));
    for (final style in [
      theme.filledButtonTheme.style,
      theme.outlinedButtonTheme.style,
      theme.textButtonTheme.style,
      theme.segmentedButtonTheme.style,
    ]) {
      expect(style?.shape?.resolve({}), rounded(10));
    }
  });

  // The accent is a pale lime: readable as a fill, not as text on white.
  test('text buttons and spinners are not drawn in the accent', () {
    final theme = buildAppTheme();

    expect(theme.textButtonTheme.style?.foregroundColor?.resolve({}),
        AppColors.text);
    expect(theme.outlinedButtonTheme.style?.foregroundColor?.resolve({}),
        AppColors.text);
    expect(theme.progressIndicatorTheme.color, AppColors.text);
  });

  // A fixed text colour must not make a disabled button look usable.
  test('a disabled text or outlined button still looks disabled', () {
    final theme = buildAppTheme();

    for (final style in [
      theme.outlinedButtonTheme.style,
      theme.textButtonTheme.style,
    ]) {
      final disabled =
          style?.foregroundColor?.resolve({WidgetState.disabled});
      expect(disabled, isNot(AppColors.text));
    }
  });
}
