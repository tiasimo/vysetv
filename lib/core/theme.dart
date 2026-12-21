import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Atlas: the app's colours, for night (the original look) and day. [light] is set by
/// [ThemeModeController] from Settings → Aspetto (Sistema, Chiaro, Scuro).
class VyseColors {
  static bool light = false;

  // Atlas: night blue like the icon's sky by night; a cool lavender-white by day.
  static Color get bg => light ? const Color(0xFFF3F4FB) : const Color(0xFF080C18);
  static Color get surface => light ? const Color(0xFFFFFFFF) : const Color(0xFF0F1529);
  static Color get surfaceHi => light ? const Color(0xFFE7E9F6) : const Color(0xFF19203B);
  static Color get stroke => light ? const Color(0x1A0B1030) : const Color(0x16FFFFFF);
  static Color get strokeHi => light ? const Color(0x400B1030) : const Color(0x36FFFFFF);
  static Color get text => light ? const Color(0xFF121528) : const Color(0xFFF2F4FF);
  static Color get textDim => light ? const Color(0xFF4A4F6E) : const Color(0xFFA6ADCC);
  static Color get textFaint => light ? const Color(0xFF7E84A6) : const Color(0xFF656D92);

  /// The Appearance theme's colour (Settings → Aspetto), set from main.
  static Color Function() themeColor = () => const Color(0xFF8C7CFF);
  static Color? Function() themeHot = () => const Color(0xFFC77DFF);

  /// By day the same hue, deep enough to read on white.
  static Color _day(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness - .14).clamp(.28, .5)).withSaturation((h.saturation + .05).clamp(0.0, 1.0)).toColor();
  }

  static Color get accent => light ? _day(themeColor()) : themeColor();
  static Color get accentHot {
    final hot = themeHot() ?? HSLColor.fromColor(themeColor()).withLightness(.45).toColor();
    return light ? _day(hot) : hot;
  }

  static const violet = Color(0xFF7A5CFF);
  static const star = Color(0xFFFFC23A);

  /// What the original dark look drew in translucent white (hover tints, soft boxes, dividers):
  /// black in day mode, so they still show on a light page.
  static Color get ink => light ? Colors.black : Colors.white;

  /// The "strongest" colour: white at night, near-black by day. For selected chips, primary
  /// buttons and hover fills, with [onStrong] on top.
  static Color get strong => light ? const Color(0xFF15161F) : Colors.white;
  static Color get onStrong => light ? Colors.white : Colors.black;

  /// A fixed night colour, and the one to use instead by day.
  static Color pick(int night, int day) => Color(light ? day : night);
}

/// Day, night or whatever the system is set to.
class ThemeModeController {
  /// Settings value: 'system', 'light' or 'dark'.
  static final mode = ValueNotifier<String>('dark');

  static bool resolveLight(String mode, Brightness platform) => switch (mode) {
    'light' => true,
    'dark' => false,
    _ => platform == Brightness.light,
  };
}

ThemeData buildVyseTheme() {
  final base = ThemeData(
    brightness: VyseColors.light ? Brightness.light : Brightness.dark,
    useMaterial3: true,
    // google_fonts 9 speaks material_ui's TextTheme, so take just the family (this also starts the download).
    fontFamily: GoogleFonts.inter().fontFamily,
    scaffoldBackgroundColor: VyseColors.bg,
    colorScheme: VyseColors.light
        ? ColorScheme.light(primary: VyseColors.accent, secondary: VyseColors.violet, surface: VyseColors.surface)
        : ColorScheme.dark(primary: VyseColors.accent, secondary: VyseColors.violet, surface: VyseColors.surface),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: VyseColors.text,
      displayColor: VyseColors.text,
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 500),
      decoration: BoxDecoration(
        color: VyseColors.surfaceHi,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: VyseColors.stroke),
      ),
      textStyle: TextStyle(color: VyseColors.text, fontSize: 12),
    ),
  );
}

/// Drag-to-scroll with mouse and trackpad, no scrollbars: feels like a native media app.
class VyseScrollBehavior extends MaterialScrollBehavior {
  const VyseScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}
