import 'package:flutter_test/flutter_test.dart';
import 'package:waynote/data/models/area.dart';
import 'package:waynote/engine/geofence_rotator.dart';

AreaModel _dummy(int i) => AreaModel(
      id: 'area-$i',
      parentId: 'ae-auh',
      level: AreaLevel.district,
      nameEn: 'Area $i',
      nameAr: 'منطقة $i',
      subtitleEn: '',
      subtitleAr: '',
      accentHexLight: '#C26D4A',
      accentHexDark: '#E59573',
      landmarkKey: 'corniche',
      anchor: GeoPoint2D(24.45 + i * 0.005, 54.35 + i * 0.005),
      entryRadiusM: 500,
      exitBufferM: 250,
      minDwellSec: 300,
      licenseClass: 'ODbL-1.0',
      polygon: const [],
      mustSee: const [],
      mustTry: const [],
      facts: const [],
    );

void main() {
  test('iOS stays strictly within 20 geofences with 1 outer refresh ring', () {
    final many = List.generate(45, _dummy);
    final planned = GeofenceRotator.plan(
      currentPosition: const GeoPoint2D(24.45, 54.35),
      allAreas: many,
      isIos: true,
    );
    expect(planned.length, 20);
    expect(planned.where((f) => f.isOuterRefreshRing).length, 1);
  });

  test('Android stays strictly within 100 geofences with 1 outer refresh ring', () {
    final many = List.generate(140, _dummy);
    final planned = GeofenceRotator.plan(
      currentPosition: const GeoPoint2D(24.45, 54.35),
      allAreas: many,
      isIos: false,
    );
    expect(planned.length, 100);
    expect(planned.where((f) => f.isOuterRefreshRing).length, 1);
  });
}
