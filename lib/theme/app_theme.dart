import 'package:flutter/material.dart';

/// Colour roles. Surfaces and text stay neutral so that severity is the only
/// strong colour on screen.
@immutable
class CrisisColors extends ThemeExtension<CrisisColors> {
  final Color background, surface, raised, line;
  final Color ink, secondary, muted;

  /// Your position, the mesh and links.
  final Color accent;
  final Color positive;
  final Color critical, high, medium, low, info;

  /// Text and icons on top of a severity colour.
  final Color onSeverity;

  const CrisisColors({
    required this.background,
    required this.surface,
    required this.raised,
    required this.line,
    required this.ink,
    required this.secondary,
    required this.muted,
    required this.accent,
    required this.positive,
    required this.critical,
    required this.high,
    required this.medium,
    required this.low,
    required this.info,
    required this.onSeverity,
  });

  /// Map paper in daylight.
  static const light = CrisisColors(
    background: Color(0xFFF5F5F2),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFEAEAE5),
    line: Color(0x1A1A1C1B),
    ink: Color(0xFF1A1C1B),
    secondary: Color(0xFF4C504C),
    muted: Color(0xFF666A65),
    accent: Color(0xFF0F5C63),
    positive: Color(0xFF2F6B3C),
    critical: Color(0xFFB3261E),
    high: Color(0xFFAD4E08),
    medium: Color(0xFF7D6000),
    low: Color(0xFF3F6B45),
    info: Color(0xFF3C6278),
    onSeverity: Color(0xFFFFFFFF),
  );

  /// The same sheet under a night lamp.
  static const dark = CrisisColors(
    background: Color(0xFF121413),
    surface: Color(0xFF1A1D1C),
    raised: Color(0xFF262A28),
    line: Color(0x1AECEEEA),
    ink: Color(0xFFECEEEA),
    secondary: Color(0xFFB0B5AF),
    muted: Color(0xFF8F958E),
    accent: Color(0xFF6FB9BE),
    positive: Color(0xFF7FB586),
    critical: Color(0xFFF2776D),
    high: Color(0xFFF0984F),
    medium: Color(0xFFDDB942),
    low: Color(0xFF7FB586),
    info: Color(0xFF86B1CA),
    onSeverity: Color(0xFF121413),
  );

  Color severity(String level) => switch (level) {
    'critical' => critical,
    'high' => high,
    'medium' => medium,
    'low' => low,
    _ => info,
  };

  @override
  CrisisColors copyWith() => this;

  @override
  CrisisColors lerp(CrisisColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension ThemeContext on BuildContext {
  CrisisColors get colors => Theme.of(this).extension<CrisisColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

class AppTheme {
  static const condensed = 'Barlow Semi Condensed';
  static const tabular = [FontFeature.tabularFigures()];

  static final light = _build(CrisisColors.light, Brightness.light);
  static final dark = _build(CrisisColors.dark, Brightness.dark);

  static TextTheme _text(CrisisColors c) {
    TextStyle style(
      double size,
      double line,
      FontWeight weight, [
      Color? color,
      String family = 'Barlow',
    ]) => TextStyle(
      fontFamily: family,
      fontSize: size,
      height: line / size,
      fontWeight: weight,
      color: color ?? c.ink,
      letterSpacing: 0,
      fontFeatures: tabular,
    );
    const regular = FontWeight.w400;
    const medium = FontWeight.w500;
    const semi = FontWeight.w600;
    return TextTheme(
      displayLarge: style(56, 56, semi, null, condensed),
      displayMedium: style(40, 44, semi, null, condensed),
      displaySmall: style(32, 36, semi, null, condensed),
      headlineLarge: style(28, 32, semi, null, condensed),
      headlineMedium: style(24, 28, semi, null, condensed),
      headlineSmall: style(20, 24, semi, null, condensed),
      titleLarge: style(20, 24, semi, null, condensed),
      titleMedium: style(16, 22, medium),
      titleSmall: style(14, 20, medium),
      bodyLarge: style(16, 24, regular),
      bodyMedium: style(15, 22, regular, c.secondary),
      bodySmall: style(13, 18, regular, c.muted),
      labelLarge: style(16, 20, medium),
      labelMedium: style(13, 16, medium, c.secondary),
      labelSmall: style(12, 16, medium, c.muted),
    );
  }

  static ThemeData _build(CrisisColors c, Brightness brightness) {
    final text = _text(c);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: c.accent,
          brightness: brightness,
        ).copyWith(
          primary: c.ink,
          onPrimary: c.background,
          secondary: c.accent,
          surface: c.surface,
          onSurface: c.ink,
          onSurfaceVariant: c.secondary,
          surfaceContainerHighest: c.raised,
          outline: c.muted,
          outlineVariant: c.line,
          error: c.critical,
          onError: c.onSeverity,
          surfaceTint: Colors.transparent,
        );
    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Barlow',
      textTheme: text,
      scaffoldBackgroundColor: c.background,
      extensions: [c],
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.secondary, size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        elevation: 0,
        height: 68,
        indicatorColor: c.raised,
        indicatorShape: control,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 22,
            color: s.contains(WidgetState.selected) ? c.ink : c.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall!.copyWith(
            color: s.contains(WidgetState.selected) ? c.ink : c.muted,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: text.labelLarge,
          shape: control,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          foregroundColor: c.ink,
          textStyle: text.labelLarge,
          side: BorderSide(color: c.ink.withValues(alpha: 0.24)),
          shape: control,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          textStyle: text.labelLarge,
          shape: control,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          textStyle: WidgetStatePropertyAll(text.titleSmall),
          side: WidgetStatePropertyAll(BorderSide(color: c.line)),
          shape: WidgetStatePropertyAll(control),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.ink : c.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) =>
                s.contains(WidgetState.selected) ? c.background : c.secondary,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: c.raised,
        labelStyle: text.titleSmall!.copyWith(color: c.secondary),
        secondaryLabelStyle: text.titleSmall,
        side: BorderSide(color: c.line),
        shape: control,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.background : c.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.raised,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? Colors.transparent : c.muted,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.accent,
        thumbColor: c.accent,
        inactiveTrackColor: c.raised,
        overlayColor: c.accent.withValues(alpha: 0.12),
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        trackHeight: 4,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        labelStyle: text.bodyMedium,
        hintStyle: text.bodyLarge!.copyWith(color: c.muted),
        contentPadding: const EdgeInsets.all(16),
        border: field(c.line),
        enabledBorder: field(c.ink.withValues(alpha: 0.2)),
        focusedBorder: field(c.accent, 2),
        errorBorder: field(c.critical),
        focusedErrorBorder: field(c.critical, 2),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: text.titleSmall!.copyWith(color: c.background),
        actionTextColor: brightness == Brightness.light
            ? CrisisColors.dark.accent
            : CrisisColors.light.accent,
        behavior: SnackBarBehavior.floating,
        shape: control,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        showDragHandle: true,
        dragHandleColor: c.line,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    );
  }
}
