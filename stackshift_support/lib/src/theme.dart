import 'package:flutter/material.dart';
import 'client.dart';
import 'models.dart';

const supportDefaultAccent = Color(0xFF7F0DF2);

Color? supportParseColor(String? value) {
  final hex = value?.trim().replaceFirst('#', '') ?? '';
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
  return Color(0xFF000000 | int.parse(hex, radix: 16));
}

Color supportOnAccent(Color accent) => accent.computeLuminance() > 0.179
    ? const Color(0xFF111114)
    : const Color(0xFFFFFFFF);

@immutable
class SupportPalette extends ThemeExtension<SupportPalette> {
  const SupportPalette({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.raised,
    required this.line,
    required this.strong,
    required this.fg,
    required this.fg2,
    required this.muted,
    required this.success,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.badge,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.accentText,
  });

  factory SupportPalette.build(Brightness brightness, Color accent) {
    final dark = brightness == Brightness.dark;
    const white = Color(0xFFFFFFFF), black = Color(0xFF000000);
    return SupportPalette(
      brightness: brightness,
      bg: dark ? const Color(0xFF121214) : white,
      surface: dark ? const Color(0xFF1B1B1F) : const Color(0xFFF6F6F8),
      raised: dark ? const Color(0xFF242429) : const Color(0xFFECECF0),
      line: dark ? const Color(0x14FFFFFF) : const Color(0xFFE7E6EB),
      strong: dark ? const Color(0xFF35353D) : const Color(0xFFD7D6DE),
      fg: dark ? white : const Color(0xFF1C1B22),
      fg2: dark ? const Color(0xFFD4D4D8) : const Color(0xFF3A3944),
      muted: dark ? const Color(0xFFA1A1AA) : const Color(0xFF6B6A76),
      success: dark ? const Color(0xFF34D399) : const Color(0xFF0F7352),
      warning: dark ? const Color(0xFFFBBF24) : const Color(0xFF8A4F00),
      warningSoft: dark ? const Color(0x1FFBBF24) : const Color(0xFFFDF1DC),
      danger: dark ? const Color(0xFFF87171) : const Color(0xFFC92A43),
      badge: dark ? const Color(0xFFEF4444) : const Color(0xFFDC2626),
      accent: accent,
      onAccent: supportOnAccent(accent),
      accentSoft: dark
          ? Color.lerp(const Color(0xFF121214), accent, 0.26)!
          : Color.lerp(white, accent, 0.13)!,
      accentText: dark
          ? Color.lerp(white, accent, 0.45)!
          : Color.lerp(black, accent, 0.82)!,
    );
  }

  final Brightness brightness;
  final Color bg, surface, raised, line, strong, fg, fg2, muted;
  final Color success, warning, warningSoft, danger, badge;
  final Color accent, onAccent, accentSoft, accentText;

  static SupportPalette of(BuildContext context) =>
      Theme.of(context).extension<SupportPalette>() ??
      SupportPalette.build(Theme.of(context).brightness, supportDefaultAccent);

  @override
  SupportPalette copyWith() => this;

  @override
  SupportPalette lerp(SupportPalette? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

abstract final class SupportType {
  static const greeting = TextStyle(
    fontSize: 26,
    height: 1.2,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.26,
  );
  static const title = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const body = TextStyle(
    fontSize: 15,
    height: 21 / 15,
    letterSpacing: 0,
  );
  static const label = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: 0,
  );
  static const meta = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0,
  );
}

const _flat = TextStyle(letterSpacing: 0);
const _flatText = TextTheme(
  displayLarge: _flat,
  displayMedium: _flat,
  displaySmall: _flat,
  headlineLarge: _flat,
  headlineMedium: _flat,
  headlineSmall: _flat,
  titleLarge: _flat,
  titleMedium: _flat,
  titleSmall: _flat,
  bodyLarge: _flat,
  bodyMedium: _flat,
  bodySmall: _flat,
  labelLarge: _flat,
  labelMedium: _flat,
  labelSmall: _flat,
);

ThemeData supportThemeData(SupportPalette p, {String? fontFamily}) {
  final dark = p.brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: p.accent,
    onPrimary: p.onAccent,
    primaryContainer: p.accentSoft,
    onPrimaryContainer: p.fg,
    secondary: p.fg2,
    onSecondary: p.bg,
    secondaryContainer: p.accentSoft,
    onSecondaryContainer: p.fg,
    tertiary: p.fg2,
    onTertiary: p.bg,
    error: p.danger,
    onError: dark ? const Color(0xFF111114) : const Color(0xFFFFFFFF),
    surface: p.bg,
    onSurface: p.fg,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.bg,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.raised,
    surfaceContainerHighest: p.raised,
    outline: p.strong,
    outlineVariant: p.line,
    inverseSurface: p.fg,
    onInverseSurface: p.bg,
    inversePrimary: p.accentText,
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
    surfaceTint: const Color(0x00000000),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    colorScheme: scheme,
    fontFamily: fontFamily,
    textTheme: _flatText,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    dividerColor: p.line,
    splashFactory: InkSparkle.splashFactory,
    extensions: [p],
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: const Color(0x00000000),
      titleTextStyle: SupportType.title.copyWith(
        color: p.fg,
        fontFamily: fontFamily,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: const Color(0x00000000),
      indicatorColor: p.accentSoft,
      height: 80,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => SupportType.meta.copyWith(
          color: states.contains(WidgetState.selected) ? p.fg : p.muted,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w500
              : FontWeight.w400,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected) ? p.fg : p.muted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        textStyle: SupportType.label.copyWith(fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.fg,
        side: BorderSide(color: p.strong),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        textStyle: SupportType.label.copyWith(fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.fg2,
        minimumSize: const Size(0, 48),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.raised,
      hintStyle: SupportType.body.copyWith(color: p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: p.strong),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.fg,
      selectionColor: p.accentSoft,
      selectionHandleColor: p.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.fg2,
      linearTrackColor: p.line,
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: p.badge,
      textColor: const Color(0xFFFFFFFF),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: const Color(0x00000000),
      showDragHandle: true,
      dragHandleColor: p.strong,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.iOS: CupertinoPageTransitionsBuilder()},
    ),
  );
}

class SupportTheme extends StatelessWidget {
  const SupportTheme({
    super.key,
    required this.client,
    required this.child,
    this.brightness,
    this.accentColor,
  });
  final StackshiftSupportClient client;
  final Widget child;
  final Brightness? brightness;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<SupportBranding?>(
        valueListenable: client.branding,
        builder: (context, branding, _) {
          final accent =
              accentColor ??
              supportParseColor(branding?.primaryColor) ??
              supportDefaultAccent;
          final palette = SupportPalette.build(
            brightness ?? Brightness.dark,
            accent,
          );
          return Theme(
            data: supportThemeData(
              palette,
              fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
            ),
            child: DefaultTextStyle.merge(
              style: SupportType.body.copyWith(color: palette.fg),
              child: child,
            ),
          );
        },
      );
}
