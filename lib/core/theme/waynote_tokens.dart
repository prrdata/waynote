import 'package:material_ui/material_ui.dart';

/// One restrained accent per city + neutral warm porcelain / obsidian surfaces.
class WaynotePalette {
  const WaynotePalette({
    required this.bg,
    required this.surface,
    required this.surfaceMuted,
    required this.ink,
    required this.inkSecondary,
    required this.inkTertiary,
    required this.line,
    required this.ok,
    required this.okBg,
    required this.warn,
    required this.warnBg,
    required this.bad,
    required this.badBg,
  });

  final Color bg;
  final Color surface;
  final Color surfaceMuted;
  final Color ink;
  final Color inkSecondary;
  final Color inkTertiary;
  final Color line;
  final Color ok;
  final Color okBg;
  final Color warn;
  final Color warnBg;
  final Color bad;
  final Color badBg;

  static const light = WaynotePalette(
    bg: Color(0xFFF6F4EF),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEFECE5),
    ink: Color(0xFF171614),
    inkSecondary: Color(0xFF5D5A53),
    inkTertiary: Color(0xFF848077),
    line: Color(0x17171614),
    ok: Color(0xFF1E7E58),
    okBg: Color(0x1F1E7E58),
    warn: Color(0xFFA66510),
    warnBg: Color(0x21A66510),
    bad: Color(0xFFB8372F),
    badBg: Color(0x1FB8372F),
  );

  static const dark = WaynotePalette(
    bg: Color(0xFF111110),
    surface: Color(0xFF1B1B19),
    surfaceMuted: Color(0xFF242320),
    ink: Color(0xFFF5F3EE),
    inkSecondary: Color(0xFFABA69C),
    inkTertiary: Color(0xFF7D7870),
    line: Color(0x1AF5F3EE),
    ok: Color(0xFF52C593),
    okBg: Color(0x2952C593),
    warn: Color(0xFFEDB25B),
    warnBg: Color(0x29EDB25B),
    bad: Color(0xFFF07B73),
    badBg: Color(0x29F07B73),
  );

  static Color parseHex(String hex) {
    final clean = hex.replaceFirst('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  static WaynotePalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

class WaynoteRadii {
  static const card = 26.0;
  static const hero = 28.0;
  static const inner = 18.0;
  static const pill = 999.0;
}
