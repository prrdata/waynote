/// Google Maps Platform ToS §3.2.3 compliant live-only overlay client.
///
/// Rules enforced here:
/// - ONLY `google_place_id` is stored persistently in the app's canonical DB.
/// - Place details / opening hours are fetched dynamically online when viewing a place.
/// - Never bundled into offline packs or used for independent point-in-polygon checks.
/// - Any ephemeral coordinate cache entry is strictly evicted after 30 calendar days.
class LiveHoursOverlay {
  const LiveHoursOverlay({
    required this.googlePlaceId,
    required this.hoursText,
    required this.fetchedAt,
    required this.attribution,
  });

  final String googlePlaceId;
  final String hoursText;
  final DateTime fetchedAt;
  final String attribution;
}

class EphemeralCoordEntry {
  const EphemeralCoordEntry({
    required this.googlePlaceId,
    required this.lat,
    required this.lng,
    required this.cachedAt,
  });

  final String googlePlaceId;
  final double lat;
  final double lng;
  final DateTime cachedAt;
}

class GooglePlacesLiveClient {
  /// Disabled by default during zero-cost validation phase ($0/mo spend).
  /// Enable only after revenue justifies paid Google Places SKUs beyond free caps.
  GooglePlacesLiveClient({this.apiKey = '', this.enabled = false});

  final String apiKey;
  final bool enabled;

  /// Explicit Pro Field Mask — avoids accidentally triggering Enterprise SKU charges.
  static const String proFieldMask = 'id,regularOpeningHours.weekdayDescriptions';

  static const Duration maxCoordCache = Duration(days: 30);

  final Map<String, EphemeralCoordEntry> _coordCache = {};

  void purgeExpiredCoordinates(DateTime now) {
    _coordCache.removeWhere((_, entry) => now.difference(entry.cachedAt) > maxCoordCache);
  }

  /// Zero-cost phase returns null so app relies on OSM/open data + "Check before you go".
  Future<LiveHoursOverlay?> fetchLiveHours(String googlePlaceId, {required bool isOnline}) async {
    if (!enabled || !isOnline || apiKey.isEmpty) return null;
    return null;
  }
}
