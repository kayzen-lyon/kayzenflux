import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

export 'package:lucide_icons_flutter/lucide_icons.dart';
export 'package:material_ui/material_ui.dart' hide Thumb;

/// Couleurs de la charte KAYZEN Flux.
@immutable
final class FluxColors extends ThemeExtension<FluxColors> {
  const FluxColors({
    required this.bg, required this.surface, required this.card, required this.ink, required this.body, required this.hairline,
    required this.primary, required this.primaryHover, required this.onPrimary, required this.primarySoft,
    required this.rail, required this.railInk, required this.railMuted, required this.gold, required this.ok, required this.danger, required this.dangerSoft, required this.shadow,
  });

  final Color bg, surface, card, ink, body, hairline, primary, primaryHover, onPrimary, primarySoft, rail, railInk, railMuted, gold, ok, danger, dangerSoft, shadow;

  static const light = FluxColors(
    bg: Color(0xFFF6F0E6), surface: Color(0xFFEEE6D8), card: Color(0xFFFFFCF6), ink: Color(0xFF14233A), body: Color(0xFF55606E), hairline: Color(0xFFE1D7C5),
    primary: Color(0xFFB4471A), primaryHover: Color(0xFF993A13), onPrimary: Color(0xFFFFFFFF), primarySoft: Color(0xFFF7E0CF),
    rail: Color(0xFF0F1D30), railInk: Color(0xFFF0E9DD), railMuted: Color(0xFF9FB0C6), gold: Color(0xFFC48C28), ok: Color(0xFF1E7A4A), danger: Color(0xFFB42318), dangerSoft: Color(0xFFFBE4DF), shadow: Color(0x2914233A),
  );
  static const dark = FluxColors(
    bg: Color(0xFF0E1724), surface: Color(0xFF142133), card: Color(0xFF17263B), ink: Color(0xFFF0E9DD), body: Color(0xFFA3AEBD), hairline: Color(0xFF25364F),
    primary: Color(0xFFE8743A), primaryHover: Color(0xFFF08A55), onPrimary: Color(0xFF1A1008), primarySoft: Color(0xFF3A241A),
    rail: Color(0xFF09111D), railInk: Color(0xFFF0E9DD), railMuted: Color(0xFF96A4B8), gold: Color(0xFFE2B252), ok: Color(0xFF5CC98A), danger: Color(0xFFF2877B), dangerSoft: Color(0xFF3B1F20), shadow: Color(0x73000000),
  );

  @override
  FluxColors copyWith() => this;

  @override
  FluxColors lerp(FluxColors? o, double t) {
    if (o == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return FluxColors(
      bg: l(bg, o.bg), surface: l(surface, o.surface), card: l(card, o.card), ink: l(ink, o.ink), body: l(body, o.body), hairline: l(hairline, o.hairline),
      primary: l(primary, o.primary), primaryHover: l(primaryHover, o.primaryHover), onPrimary: l(onPrimary, o.onPrimary), primarySoft: l(primarySoft, o.primarySoft),
      rail: l(rail, o.rail), railInk: l(railInk, o.railInk), railMuted: l(railMuted, o.railMuted), gold: l(gold, o.gold), ok: l(ok, o.ok), danger: l(danger, o.danger), dangerSoft: l(dangerSoft, o.dangerSoft), shadow: l(shadow, o.shadow),
    );
  }
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 180);
  static const slow = Duration(milliseconds: 280);
  static const curve = Cubic(0.22, 1, 0.36, 1);
}

abstract final class Radii {
  static const control = BorderRadius.all(Radius.circular(10));
  static const card = BorderRadius.all(Radius.circular(16));
}

TextStyle _style(String family, double size, double height, int weight, Color color) => TextStyle(
      fontFamily: family,
      fontSize: size,
      height: height,
      fontWeight: FontWeight.values[weight ~/ 100 - 1],
      fontVariations: [FontVariation('wght', weight.toDouble())],
      color: color,
      letterSpacing: size >= 23 ? -0.3 : 0,
      leadingDistribution: TextLeadingDistribution.even,
    );

final class FluxText {
  const FluxText(this._c);
  final FluxColors _c;
  TextStyle _d(double s, double h, int w) => _style('Outfit', s, h, w, _c.ink);
  TextStyle _b(double s, double h, int w, Color c) => _style('PlusJakartaSans', s, h, w, c);

  TextStyle get hero => _d(42, 1.1, 600);
  TextStyle get h1 => _d(34, 1.15, 600);
  TextStyle get h2 => _d(24, 1.25, 600);
  TextStyle get h3 => _d(19, 1.3, 600);
  TextStyle get nav => _d(15, 1.3, 500);
  TextStyle get lead => _b(16.5, 1.55, 400, _c.body);
  TextStyle get base => _b(15, 1.5, 400, _c.ink);
  TextStyle get strong => _b(15, 1.45, 600, _c.ink);
  TextStyle get small => _b(13.5, 1.5, 400, _c.body);
  TextStyle get label => _b(13.5, 1.4, 600, _c.ink);
  TextStyle get meta => _b(12.5, 1.45, 500, _c.body);
}

extension FluxContext on BuildContext {
  FluxColors get c => Theme.of(this).extension<FluxColors>()!;
  FluxText get t => FluxText(c);

  /// Durée d'animation, nulle si Windows demande de réduire les animations.
  Duration motion(Duration d) => MediaQuery.disableAnimationsOf(this) ? Duration.zero : d;
}

/// Chiffres de même largeur : les valeurs qui changent ne font pas bouger le texte.
extension TabularText on TextStyle {
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

ThemeData fluxTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? FluxColors.light : FluxColors.dark;
  final t = FluxText(c);
  return ThemeData(
    brightness: brightness,
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.card,
    colorScheme: ColorScheme.fromSeed(seedColor: c.primary, brightness: brightness).copyWith(primary: c.primary, onPrimary: c.onPrimary, surface: c.bg, onSurface: c.ink, error: c.danger),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    textTheme: TextTheme(bodyMedium: t.base, bodyLarge: t.base, bodySmall: t.small),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.primary, selectionColor: c.primary.withValues(alpha: 0.24), selectionHandleColor: c.primary),
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.hovered) || s.contains(WidgetState.dragged) ? 8 : 5),
      radius: const Radius.circular(8),
      crossAxisMargin: 3,
      mainAxisMargin: 4,
      thumbColor: WidgetStateProperty.resolveWith((s) => c.body.withValues(alpha: s.contains(WidgetState.hovered) || s.contains(WidgetState.dragged) ? 0.55 : 0.28)),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      showDuration: const Duration(seconds: 4),
      preferBelow: true,
      verticalOffset: 22,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: brightness == Brightness.light ? c.rail : const Color(0xFF2A3B55), borderRadius: BorderRadius.circular(8), boxShadow: [BoxShadow(color: c.shadow, blurRadius: 12, offset: const Offset(0, 4))]),
      textStyle: t.meta.copyWith(color: c.railInk),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: c.primary,
      inactiveTrackColor: c.hairline,
      secondaryActiveTrackColor: c.body.withValues(alpha: 0.35),
      thumbColor: c.primary,
      overlayColor: c.primary.withValues(alpha: 0.14),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7, elevation: 1),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      trackShape: const RoundedRectSliderTrackShape(),
    ),
    extensions: [c],
  );
}

/// Raccourci lisible : « Ctrl + K ».
String shortcutLabel(SingleActivator a) => [
      if (a.control) 'Ctrl',
      if (a.shift) 'Maj',
      if (a.alt) 'Alt',
      switch (a.trigger) {
        LogicalKeyboardKey.enter => 'Entrée',
        LogicalKeyboardKey.delete => 'Suppr',
        LogicalKeyboardKey.space => 'Espace',
        LogicalKeyboardKey.escape => 'Échap',
        final k => k.keyLabel,
      },
    ].join(' + ');
