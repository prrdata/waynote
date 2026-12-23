import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:waynote/data/local/pack_database.dart';
import 'package:waynote/data/models/area.dart';
import 'package:waynote/data/models/place.dart';
import 'package:waynote/engine/rule_engine.dart';

void main() {
  test('QuietArrivalEngine persists 7-day cooldown and daily cap across restart', () {
    final raw = File('backend/pack_builder/uae_pilot_data.json').readAsStringSync();
    final store = WaynotePackStore.fromJsonString(raw);
    final t0 = DateTime.utc(2026, 12, 23, 10);

    final firstRun = QuietArrivalEngine(areas: [...store.areas]);
    firstRun.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0));
    final fired = firstRun.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(minutes: 6))));
    expect(fired.kind, ArrivalDecisionKind.notify);

    // Simulate app killed & restarted -> load exported engine state
    final exported = firstRun.exportState();
    final secondRun = QuietArrivalEngine(areas: [...store.areas])..importState(exported);
    final revisit = secondRun.process(LocationObservation(point: const GeoPoint2D(24.4770, 54.3420), accuracyM: 20, timestamp: t0.add(const Duration(hours: 3))));
    expect(revisit.kind, ArrivalDecisionKind.silentNoChange);

    // AreaModel & PlaceModel round-trip cleanly for Airplane Mode live cache
    final areaRoundTrip = AreaModel.fromJson(store.areas.first.toJson());
    expect(areaRoundTrip.nameEn, store.areas.first.nameEn);
    final placeRoundTrip = PlaceModel.fromJson(store.places.first.toJson());
    expect(placeRoundTrip.nameEn, store.places.first.nameEn);
  });
}
