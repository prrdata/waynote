import 'dart:math';
import '../data/models/area.dart';

/// Offline geographic helpers (Haversine distance & ray-casting containment).
/// Uses OpenStreetMap-derived open polygons ONLY — never Google coordinates.
double haversineMeters(GeoPoint2D a, GeoPoint2D b) {
  const earthRadiusM = 6371000.0;
  final dLat = _degToRad(b.lat - a.lat);
  final dLng = _degToRad(b.lng - a.lng);
  final lat1 = _degToRad(a.lat);
  final lat2 = _degToRad(b.lat);
  final h = sin(dLat / 2) * sin(dLat / 2) +
      cos(lat1) * cos(lat2) * sin(dLng / 2) * sin(dLng / 2);
  return 2 * earthRadiusM * atan2(sqrt(h), sqrt(1 - h));
}

double _degToRad(double deg) => deg * (pi / 180.0);

bool pointInPolygon(GeoPoint2D point, List<GeoPoint2D> polygon) {
  if (polygon.length < 3) return false;
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final xi = polygon[i].lng;
    final yi = polygon[i].lat;
    final xj = polygon[j].lng;
    final yj = polygon[j].lat;
    final intersects = ((yi > point.lat) != (yj > point.lat)) &&
        (point.lng < (xj - xi) * (point.lat - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi);
    if (intersects) inside = !inside;
  }
  return inside;
}

/// Returns matching areas sorted from highest level (country=1) to lowest (district=3).
List<AreaModel> findContainingAreas(GeoPoint2D point, List<AreaModel> areas) {
  final hits = areas.where((a) => pointInPolygon(point, a.polygon)).toList();
  hits.sort((a, b) => a.level.rank.compareTo(b.level.rank));
  return hits;
}

/// Checks if a point has exited an area *beyond* its exit hysteresis buffer.
/// Prevents oscillating enter/exit buzz near bridges and glass urban canyons.
bool isOutsideHysteresisBuffer(GeoPoint2D point, AreaModel area) {
  if (pointInPolygon(point, area.polygon)) return false;
  return haversineMeters(point, area.anchor) > (area.entryRadiusM + area.exitBufferM);
}
