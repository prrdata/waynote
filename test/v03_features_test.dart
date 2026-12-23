import 'package:flutter_test/flutter_test.dart';
import 'package:waynote/core/theme/calm_themes.dart';
import 'package:waynote/data/models/journal_entry.dart';
import 'package:waynote/engine/contextual_guide.dart';

void main() {
  test('JournalEntry round-trips cleanly via JSON for local persistence', () {
    final now = DateTime.utc(2026, 12, 23, 10, 45);
    final original = JournalEntry(
      id: 'j-1',
      areaId: 'ae-auh-saadiyat',
      areaName: 'Saadiyat Island',
      placeId: 'louvre-auh',
      placeName: 'Louvre Abu Dhabi',
      mood: JournalMood.inspired,
      note: 'Sunlight filtered cleanly through the dome.',
      lightTag: 'Soft morning',
      createdAt: now,
    );
    final decoded = JournalEntry.fromJson(original.toJson());
    expect(decoded.id, original.id);
    expect(decoded.mood, JournalMood.inspired);
    expect(decoded.placeName, 'Louvre Abu Dhabi');
    expect(decoded.note, original.note);
  });

  test('ContextualGuide adapts calm advice across UAE time windows', () {
    expect(ContextualGuide.tipFor(areaId: 'ae-auh-corniche', hour: 7).windowLabel, 'Morning light');
    expect(ContextualGuide.tipFor(areaId: 'ae-auh-saadiyat', hour: 13).windowLabel, 'Midday shade');
    expect(ContextualGuide.tipFor(areaId: 'ae-dxb-downtown', hour: 17).windowLabel, 'Golden hour');
    expect(ContextualGuide.tipFor(areaId: 'ae-auh-reem', hour: 21).windowLabel, 'Evening calm');
  });

  test('All 6 peaceful themes resolve valid colors', () {
    for (final t in CalmThemeId.values) {
      final c = CalmThemeColors.forPreset(
        t,
        cityAccentLightHex: '#C26D4A',
        cityAccentDarkHex: '#E59573',
      );
      expect(c.accentLight.a, 1.0);
      expect(c.accentDark.a, 1.0);
    }
  });
}
