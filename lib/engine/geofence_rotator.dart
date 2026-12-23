import '../data/models/area.dart';
import 'geometry.dart';

class GeofenceSpec {
  const GeofenceSpec({
    required this.identifier,
    required this.center,
    required this.radiusM,
    required this.isOuterRefreshRing,
    required this.level,
  });

  final String identifier;
  final GeoPoint2D center;
  final double radiusM;
  final bool isOuterRefreshRing;
  final AreaLevel level;
}

/// Keeps active geofences strictly inside hard OS limits:
/// - iOS CLMonitor / CLCircularRegion: max 20 total (19 nearest + 1 outer refresh ring)
/// - Android GeofencingClient: max 100 total (80 nearest + 20 anchors)
class GeofenceRotator {
  static const int iosMaxSlots = 20;
  static const int androidMaxSlots = 100;

  static List<GeofenceSpec> plan({
    required GeoPoint2D currentPosition,
    required List<AreaModel> allAreas,
    required bool isIos,
  }) {
    final maxSlots = isIos ? iosMaxSlots : androidMaxSlots;
    final reserveOuterRing = 1;
    final areaSlots = maxSlots - reserveOuterRing;

    final sorted = [...allAreas]
      ..sort((a, b) => haversineMeters(currentPosition, a.anchor)
          .compareTo(haversineMeters(currentPosition, b.anchor)));

    final selected = sorted.take(areaSlots).toList();
    final fences = selected
        .map(
          (a) => GeofenceSpec(
            identifier: a.id,
            center: a.anchor,
            radiusM: (a.entryRadiusM).toDouble(),
            isOuterRefreshRing: false,
            level: a.level,
          ),
        )
        .toList();

    final furthestSelectedDist = selected.isEmpty
        ? 5000.0
        : haversineMeters(currentPosition, selected.last.anchor);
    final refreshRadius = furthestSelectedDist.clamp(3500.0, 25000.0);

    fences.add(
      GeofenceSpec(
        identifier: '__waynote_refresh_ring__',
        center: currentPosition,
        radiusM: refreshRadius,
        isOuterRefreshRing: true,
        level: AreaLevel.city,
      ),
    );

    assert(fences.length <= maxSlots);
    return fences;
  }
}
