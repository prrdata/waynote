import 'package:material_ui/material_ui.dart';

enum CalmThemeId {
  cityAuto('City Auto', 'Matches each city softly'),
  sandstone('Sandstone', 'Warm desert limestone'),
  oasisSage('Oasis Sage', 'Coastal mangrove green'),
  lagoonMist('Lagoon Mist', 'Quiet Gulf blue-slate'),
  desertLinen('Desert Linen', 'Soft dune amber'),
  twilightInk('Twilight Ink', 'Evening lavender-slate');

  const CalmThemeId(this.label, this.tagline);
  final String label;
  final String tagline;

  static CalmThemeId fromName(String? name) {
    return CalmThemeId.values.firstWhere(
      (t) => t.name == name,
      orElse: () => CalmThemeId.sandstone,
    );
  }
}

enum AppearancePref {
  system('Auto'),
  light('Light'),
  dark('Dark');

  const AppearancePref(this.label);
  final String label;

  ThemeMode get themeMode {
    switch (this) {
      case AppearancePref.light:
        return ThemeMode.light;
      case AppearancePref.dark:
        return ThemeMode.dark;
      case AppearancePref.system:
        return ThemeMode.system;
    }
  }

  static AppearancePref fromName(String? name) {
    return AppearancePref.values.firstWhere(
      (m) => m.name == name,
      orElse: () => AppearancePref.system,
    );
  }
}

class CalmThemeColors {
  const CalmThemeColors({
    required this.accentLight,
    required this.accentDark,
    required this.bgLight,
    required this.bgDark,
  });

  final Color accentLight;
  final Color accentDark;
  final Color bgLight;
  final Color bgDark;

  static CalmThemeColors forPreset(
    CalmThemeId id, {
    required String cityAccentLightHex,
    required String cityAccentDarkHex,
  }) {
    switch (id) {
      case CalmThemeId.cityAuto:
        return CalmThemeColors(
          accentLight: _hex(cityAccentLightHex),
          accentDark: _hex(cityAccentDarkHex),
          bgLight: const Color(0xFFF6F4EF),
          bgDark: const Color(0xFF111110),
        );
      case CalmThemeId.sandstone:
        return const CalmThemeColors(
          accentLight: Color(0xFFB5684A),
          accentDark: Color(0xFFE09878),
          bgLight: Color(0xFFF7F3EE),
          bgDark: Color(0xFF131110),
        );
      case CalmThemeId.oasisSage:
        return const CalmThemeColors(
          accentLight: Color(0xFF3E6F5B),
          accentDark: Color(0xFF83B9A0),
          bgLight: Color(0xFFF2F5F2),
          bgDark: Color(0xFF0F1412),
        );
      case CalmThemeId.lagoonMist:
        return const CalmThemeColors(
          accentLight: Color(0xFF3B6982),
          accentDark: Color(0xFF84B4CD),
          bgLight: Color(0xFFF2F5F7),
          bgDark: Color(0xFF0F1316),
        );
      case CalmThemeId.desertLinen:
        return const CalmThemeColors(
          accentLight: Color(0xFF9A7331),
          accentDark: Color(0xFFDBB772),
          bgLight: Color(0xFFF8F5ED),
          bgDark: Color(0xFF14120E),
        );
      case CalmThemeId.twilightInk:
        return const CalmThemeColors(
          accentLight: Color(0xFF5A5D85),
          accentDark: Color(0xFFA9ABCF),
          bgLight: Color(0xFFF4F3F7),
          bgDark: Color(0xFF111116),
        );
    }
  }

  static Color _hex(String hex) {
    final clean = hex.replaceFirst('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }
}
