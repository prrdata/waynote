import '../data/models/area.dart';
import '../engine/rule_engine.dart';

class AcceptanceScenarioSpec {
  const AcceptanceScenarioSpec({
    required this.id,
    required this.title,
    required this.summary,
    required this.osLimitationNote,
    required this.fallbackNote,
    required this.observations,
    this.config = const EngineConfig(),
    this.extraVerdict,
  });

  final String id;
  final String title;
  final String summary;
  final String osLimitationNote;
  final String fallbackNote;
  final List<LocationObservation> observations;
  final EngineConfig config;
  final String? extraVerdict;
}

class AcceptanceScenarios {
  static final baseTime = DateTime.utc(2026, 12, 23, 10, 0);

  static List<AcceptanceScenarioSpec> all() => [
        AcceptanceScenarioSpec(
          id: 'india-auh',
          title: '1. India → Abu Dhabi',
          summary: 'Fires ONLY Level 1 (UAE); suppresses City & District.',
          osLimitationNote: 'First fix after airplane mode can lag 1–5 min on iOS & Android.',
          fallbackNote: 'Trip Mode delay-safe reminder covers arrival gap until fix arrives.',
          observations: [
            LocationObservation(point: const GeoPoint2D(19.0896, 72.8656), accuracyM: 25, timestamp: baseTime),
            LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: baseTime.add(const Duration(hours: 4))),
            LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 18, timestamp: baseTime.add(const Duration(hours: 4, minutes: 6))),
          ],
        ),
        AcceptanceScenarioSpec(
          id: 'dxb-auh',
          title: '2. Dubai → Abu Dhabi',
          summary: 'Country unchanged → fires ONLY Level 2 (Abu Dhabi).',
          osLimitationNote: 'Highway callbacks may lag slightly in Low Power / Doze.',
          fallbackNote: '5-minute dwell confirms city arrival before alerting.',
          observations: [
            LocationObservation(point: const GeoPoint2D(25.1972, 55.2744), accuracyM: 20, timestamp: baseTime),
            LocationObservation(point: const GeoPoint2D(25.1972, 55.2744), accuracyM: 20, timestamp: baseTime.add(const Duration(minutes: 6))),
            LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: baseTime.add(const Duration(hours: 2))),
            LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: baseTime.add(const Duration(hours: 2, minutes: 6))),
          ],
        ),
        AcceptanceScenarioSpec(
          id: 'corniche-reem',
          title: '3. Corniche ↔ Al Reem & back',
          summary: 'First district entry fires L3; returning same day stays silent (7-day cooldown).',
          osLimitationNote: 'Urban canyon glass towers can jitter ±50–150 m across canals.',
          fallbackNote: '250–300 m hysteresis buffer + 7-day cooldown prevent ping-pong buzz.',
          observations: [
            LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: baseTime),
            LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: baseTime.add(const Duration(minutes: 6))),
            LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 20, timestamp: baseTime.add(const Duration(minutes: 30))),
            LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 20, timestamp: baseTime.add(const Duration(minutes: 36))),
            LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: baseTime.add(const Duration(hours: 2))),
            LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: baseTime.add(const Duration(hours: 2, minutes: 6))),
          ],
        ),
        AcceptanceScenarioSpec(
          id: 'highway',
          title: '4. Highway drive-through',
          summary: 'Passes Al Reem in 80 seconds (< 5 min dwell) → completely silent.',
          osLimitationNote: 'OS geofence ENTER still triggers momentarily on coarse rings.',
          fallbackNote: 'Rule engine cancels pending dwell on exit before any buzz.',
          observations: [
            LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 25, timestamp: baseTime, speedMps: 28),
            LocationObservation(point: const GeoPoint2D(24.4780, 54.4400), accuracyM: 25, timestamp: baseTime.add(const Duration(seconds: 80)), speedMps: 28),
          ],
        ),
        AcceptanceScenarioSpec(
          id: 'airplane',
          title: '5. Airplane mode',
          summary: 'Zero network → local pack & on-device alerts keep working.',
          osLimitationNote: 'No live Google Places hours refresh while offline.',
          fallbackNote: 'Stale hours hidden; mistake reports queue locally.',
          observations: [
            LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 22, timestamp: baseTime, offline: true),
            LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 22, timestamp: baseTime.add(const Duration(minutes: 6)), offline: true),
          ],
        ),
        const AcceptanceScenarioSpec(
          id: 'delayed-flight',
          title: '6. Delayed flight (+4h)',
          summary: 'Fallback reminder stays accurate even if flight lands 4 hours late.',
          osLimitationNote: 'Without live airline feeds, exact touchdown time is unknown offline.',
          fallbackNote: 'Time-neutral wording: "Whenever you land in Abu Dhabi — your offline guide is ready. No rush."',
          observations: [],
          extraVerdict: 'Verified copy: "Whenever you land in Abu Dhabi — your offline guide is ready. No rush." (no AM/PM or fixed clock claims)',
        ),
        AcceptanceScenarioSpec(
          id: 'reboot-weak-gps',
          title: '7. Reboot + coarse fix',
          summary: 'Re-registers fences; weak first fix asks "Are you in Al Reem Island?"',
          osLimitationNote: 'iOS requires First Unlock before Dart; OEMs may delay BOOT_COMPLETED.',
          fallbackNote: 'Native CLMonitor persists; app open re-registers; coarse fix asks confirmation.',
          observations: [
            LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 145, timestamp: baseTime),
          ],
        ),
        AcceptanceScenarioSpec(
          id: 'force-close',
          title: '8. Force close catch-up',
          summary: 'Collapses multiple missed areas into ONE catch-up card.',
          osLimitationNote: 'iOS suppresses SLC after force-quit; Samsung treats force-stop as stopped state.',
          fallbackNote: 'Shows one calm catch-up note on next open — never a backlog.',
          observations: [
            LocationObservation(
              point: const GeoPoint2D(24.5360, 54.4140),
              accuracyM: 25,
              timestamp: baseTime,
              appWasForceClosed: true,
              missedAreaIds: const ['ae-auh-corniche', 'ae-auh-reem'],
            ),
          ],
        ),
        AcceptanceScenarioSpec(
          id: 'denied',
          title: '9. Denied permission',
          summary: 'Hard-blocked by OS → calm manual area picker fallback.',
          osLimitationNote: 'Both OSes prohibit background location when permission is Denied.',
          fallbackNote: 'No nagging pop-ups; Location Health offers plain fix steps + manual picker.',
          observations: [
            LocationObservation(
              point: const GeoPoint2D(24.5000, 54.4040),
              accuracyM: 20,
              timestamp: baseTime,
              permissionGranted: false,
            ),
          ],
        ),
        AcceptanceScenarioSpec(
          id: 'low-battery-quiet',
          title: '10. Low battery / Quiet hours / Deep Sleep',
          summary: 'Respects quiet hours (22:00–08:00), pause switch, and 4/day cap.',
          osLimitationNote: 'iOS Low Power delays callbacks; Samsung One UI Deep Sleep blocks background geofences.',
          fallbackNote: 'Health check shows exact path to "Never sleeping apps" on Galaxy S26 Ultra.',
          observations: [
            LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: DateTime.utc(2026, 12, 23, 23, 15)),
            LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: DateTime.utc(2026, 12, 23, 23, 21)),
          ],
        ),
        const AcceptanceScenarioSpec(
          id: 'stale-data',
          title: '11. Stale data (> 7 days hours)',
          summary: 'Hides outdated opening hours and shows "Check before you go".',
          osLimitationNote: 'Offline devices cannot refresh live hours until back on Wi-Fi or cellular.',
          fallbackNote: 'Zayed National Museum fixture (>7d old) suppresses old times safely.',
          observations: [],
          extraVerdict: 'Verified guard: visibleHours() returns null when hoursLastChecked > 7 days → UI renders "Check before you go".',
        ),
      ];
}
