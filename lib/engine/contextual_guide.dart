/// Climate- and time-of-day-aware calm context engine.
/// Distinct from navigation apps: gives ONE humane, quiet rhythm tip instead of clutter.
class QuietMomentTip {
  const QuietMomentTip({
    required this.windowLabel,
    required this.tip,
    required this.paceLabel,
  });

  final String windowLabel;
  final String tip;
  final String paceLabel;
}

class ContextualGuide {
  static String lightTagForHour(int hour) {
    if (hour >= 5 && hour < 10) return 'Soft morning';
    if (hour >= 10 && hour < 16) return 'Bright midday';
    if (hour >= 16 && hour < 19) return 'Golden hour';
    return 'Calm evening';
  }

  static QuietMomentTip tipFor({required String areaId, required int hour}) {
    final isOutdoorCoast = areaId.contains('corniche') || areaId.contains('saadiyat') || areaId.contains('reem');
    if (hour >= 5 && hour < 10) {
      return QuietMomentTip(
        windowLabel: 'Morning light',
        tip: isOutdoorCoast
            ? 'Coolest sea breeze of the day — ideal for a quiet waterfront walk before midday heat.'
            : 'Soft morning shadows and thinner crowds around the main plazas.',
        paceLabel: 'Unhurried · 45 min',
      );
    }
    if (hour >= 10 && hour < 16) {
      return QuietMomentTip(
        windowLabel: 'Midday shade',
        tip: areaId.contains('saadiyat')
            ? 'Step beneath Louvre Abu Dhabi’s dome or into Zayed National Museum for the sharpest light play.'
            : 'Best hour for indoor galleries, stone courtyards, or an unhurried coffee out of the sun.',
        paceLabel: 'Indoors · 60–90 min',
      );
    }
    if (hour >= 16 && hour < 19) {
      return QuietMomentTip(
        windowLabel: 'Golden hour',
        tip: areaId.contains('downtown')
            ? 'Warm light reflects across Burj Lake — cross the Souk Al Bahar bridge just before sunset.'
            : 'Peak hour for gentle coastal color, cycling paths, and museum terrace pauses.',
        paceLabel: 'Golden · 40 min',
      );
    }
    return QuietMomentTip(
      windowLabel: 'Evening calm',
      tip: areaId.contains('reem')
          ? 'Towers light up across the canal — quiet park edges feel calm after 20:00.'
          : 'Comfortable evening air for slow walks, courtyard dinners, and skyline views.',
      paceLabel: 'Relaxed · Evening',
    );
  }

  static String bestWindowForArea(String areaId) {
    if (areaId.contains('saadiyat')) return 'Late morning or sunset';
    if (areaId.contains('corniche')) return 'Sunrise & golden hour';
    if (areaId.contains('reem')) return 'Late afternoon';
    if (areaId.contains('downtown')) return 'Dusk & evening';
    return 'Morning or sunset';
  }
}
