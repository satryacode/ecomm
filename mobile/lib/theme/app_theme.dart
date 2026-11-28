import 'package:material_ui/material_ui.dart';

/// The palette. These are the only hex values in the app: every widget that
/// needs a colour reads it from here.
abstract final class AppColors {
  static const Color accent = Color(0xFFC6F24E);

  /// [accent] darkened until it can be read as text on [page] and [card].
  static const Color accentText = Color(0xFF4F6B0A);

  /// Text and icons drawn on top of [accent].
  static const Color onAccent = Color(0xFF16200C);

  static const Color sidebar = Color(0xFF0F1511);
  static const Color page = Color(0xFFEEF1EC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color text = Color(0xFF121712);
  static const Color textSecondary = Color(0xFF6B7A66);
  static const Color warning = Color(0xFFB8701C);

  /// Sold out, errors and cancelling.
  static const Color danger = Color(0xFFA4544F);

  /// Fills a sold-out card: a pale shade of [danger], light enough for
  /// [danger] text to stay readable on it.
  static const Color soldOutCard = Color(0xFFF7ECEB);
}

const double _cardRadius = 14;
const double _controlRadius = 10;

ThemeData buildAppTheme() {
  // fromSeed fills in the roles the palette does not name.
  final colors = ColorScheme.fromSeed(seedColor: AppColors.accent).copyWith(
    primary: AppColors.accent,
    onPrimary: AppColors.onAccent,
    surface: AppColors.card,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textSecondary,
    error: AppColors.danger,
  );

  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(_controlRadius),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: AppColors.page,
    cardTheme: CardThemeData(
      color: AppColors.card,
      // A soft, thin shadow.
      elevation: 1,
      shadowColor: AppColors.text.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_cardRadius),
      ),
    ),
    // The accent is a pale lime. It works as a fill but cannot be read as text
    // on white, so everything that would be drawn in it by default uses the
    // text colour instead.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: controlShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        shape: controlShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.text,
        shape: controlShape,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(shape: controlShape),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_controlRadius),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_controlRadius),
        borderSide: const BorderSide(color: AppColors.text, width: 2),
      ),
      floatingLabelStyle: const TextStyle(color: AppColors.text),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.text,
      selectionColor: AppColors.textSecondary.withValues(alpha: 0.35),
      selectionHandleColor: AppColors.text,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.text,
    ),
  );
}
