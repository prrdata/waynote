import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:waynote/data/local/pack_database.dart';
import 'package:waynote/data/models/area.dart';
import 'package:waynote/engine/rule_engine.dart';
import 'package:waynote/engine/trip_reminders.dart';

void main() {
  late WaynotePackStore store;

  setUpAll(() {
    final raw = File('backend/pack_builder/uae_pilot_data.json').readAsStringSync();
    store = WaynotePackStore.fromJsonString(raw);
  });

  test('1. India -> Abu Dhabi fires ONLY Level 1 (UAE)', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final t0 = DateTime.utc(2026, 12, 23, 10);
    expect(e.process(LocationObservation(point: const GeoPoint2D(19.0896, 72.8656), accuracyM: 25, timestamp: t0)).kind, ArrivalDecisionKind.silentNoChange);
    expect(e.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: t0.add(const Duration(hours: 4)))).kind, ArrivalDecisionKind.suppressDwellPending);
    final fired = e.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 18, timestamp: t0.add(const Duration(hours: 4, minutes: 6))));
    expect(fired.kind, ArrivalDecisionKind.notify);
    expect(fired.notification?.level, AreaLevel.country);
  });

  test('2. Dubai -> Abu Dhabi fires Level 2 (Abu Dhabi)', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final t0 = DateTime.utc(2026, 12, 23, 10);
    e.process(LocationObservation(point: const GeoPoint2D(25.1972, 55.2744), accuracyM: 20, timestamp: t0));
    e.process(LocationObservation(point: const GeoPoint2D(25.1972, 55.2744), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 6))));
    e.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(hours: 2))));
    final res = e.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(hours: 2, minutes: 6))));
    expect(res.kind, ArrivalDecisionKind.notify);
    expect(res.notification?.areaId, 'ae-auh');
  });

  test('3. Corniche -> Al Reem -> Corniche suppresses repeat within 7 days', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final t0 = DateTime.utc(2026, 12, 23, 10);
    // Warm up country + city via Corniche arrival
    e.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0));
    e.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 6))));
    // Move to Al Reem -> fires L3
    e.process(LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 30))));
    final reem = e.process(LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 36))));
    expect(reem.notification?.areaId, 'ae-auh-reem');
    // Return to Corniche same afternoon -> suppressed by 7-day cooldown
    e.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(hours: 2))));
    final back = e.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(hours: 2, minutes: 6))));
    expect(back.kind, ArrivalDecisionKind.suppressCooldown);
  });

  test('4. Highway drive-through (<5 min) stays silent', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final t0 = DateTime.utc(2026, 12, 23, 10);
    final enter = e.process(LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 25, timestamp: t0, speedMps: 28));
    final exit = e.process(LocationObservation(point: const GeoPoint2D(24.4780, 54.4400), accuracyM: 25, timestamp: t0.add(const Duration(seconds: 80)), speedMps: 28));
    expect(enter.kind, ArrivalDecisionKind.suppressDwellPending);
    expect(exit.kind, isNot(ArrivalDecisionKind.notify));
  });

  test('5. Airplane mode generates offline notification', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final t0 = DateTime.utc(2026, 12, 23, 12);
    e.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 22, timestamp: t0, offline: true));
    final res = e.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 22, timestamp: t0.add(const Duration(minutes: 6)), offline: true));
    expect(res.notification?.generatedOffline, isTrue);
    expect(res.notification?.body, contains('Offline pack'));
  });

  test('6. Delayed flight reminder copy stays time-neutral', () {
    final title = TripReminderCopy.titleFor('Abu Dhabi');
    final body = TripReminderCopy.bodyFor(city: 'Abu Dhabi', packReady: true);
    expect(title, contains('Whenever you land'));
    expect(body, contains('no rush'));
  });

  test('7. Weak GPS asks confirmation instead of guessing', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final res = e.process(LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 145, timestamp: DateTime.utc(2026, 12, 23, 10)));
    expect(res.kind, ArrivalDecisionKind.promptWeakGps);
    expect(res.weakGpsCandidate?.nameEn, 'Al Reem Island');
  });

  test('8. Force close collapses missed areas into ONE catch-up card', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final res = e.process(LocationObservation(
      point: const GeoPoint2D(24.5360, 54.4140),
      accuracyM: 25,
      timestamp: DateTime.utc(2026, 12, 23, 14),
      appWasForceClosed: true,
      missedAreaIds: const ['ae-auh-corniche', 'ae-auh-reem'],
    ));
    expect(res.kind, ArrivalDecisionKind.catchUpCollapsed);
    expect(res.catchUpCard?.skippedCount, 2);
  });

  test('9. Denied permission suppresses auto alerts cleanly', () {
    final e = QuietArrivalEngine(areas: store.areas);
    final res = e.process(LocationObservation(
      point: const GeoPoint2D(24.5000, 54.4040),
      accuracyM: 20,
      timestamp: DateTime.utc(2026, 12, 23, 10),
      permissionGranted: false,
    ));
    expect(res.kind, ArrivalDecisionKind.suppressPermissionDenied);
  });

  test('10. Pause, quiet hours, and 4-per-day cap are enforced', () {
    final t0 = DateTime.utc(2026, 12, 23, 10);
    final pausedEngine = QuietArrivalEngine(areas: store.areas, config: const EngineConfig(paused: true));
    pausedEngine.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: t0));
    expect(pausedEngine.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 6)))).kind, ArrivalDecisionKind.suppressPaused);

    final quietEngine = QuietArrivalEngine(areas: store.areas);
    final night = DateTime.utc(2026, 12, 23, 23, 15);
    quietEngine.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: night));
    expect(quietEngine.process(LocationObservation(point: const GeoPoint2D(24.5337, 54.3981), accuracyM: 20, timestamp: night.add(const Duration(minutes: 6)))).kind, ArrivalDecisionKind.suppressQuietHours);

    final capEngine = QuietArrivalEngine(areas: store.areas, config: const EngineConfig(maxAlertsPerDay: 1));
    capEngine.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0));
    expect(capEngine.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 6)))).kind, ArrivalDecisionKind.notify);
    capEngine.process(LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 30))));
    expect(capEngine.process(LocationObservation(point: const GeoPoint2D(24.5000, 54.4040), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 36)))).kind, ArrivalDecisionKind.suppressDailyCap);
  });

  test('11. Stale hours (>7 days) are hidden', () {
    final znm = store.places.firstWhere((p) => p.id == 'znm-auh');
    expect(znm.visibleHours(DateTime.utc(2026, 12, 23)), isNull);
  });
}
