import 'fact.dart';

enum PlaceCategory {
  history('History'),
  scenery('Scenery'),
  mall('Malls'),
  food('Food'),
  experience('Experiences');

  const PlaceCategory(this.label);
  final String label;

  static PlaceCategory fromString(String value) {
    return PlaceCategory.values.firstWhere(
      (c) => c.name == value,
      orElse: () => PlaceCategory.history,
    );
  }
}

class PlaceModel {
  const PlaceModel({
    required this.id,
    required this.areaId,
    required this.category,
    required this.nameEn,
    required this.nameAr,
    required this.summaryEn,
    required this.lat,
    required this.lng,
    required this.isHalal,
    required this.isVegetarian,
    required this.isSponsored,
    required this.factEn,
    required this.sources,
    this.sponsorLabel,
    this.googlePlaceId,
    this.hoursText,
    this.hoursLastChecked,
    this.photoUrl,
    this.distanceM,
    this.isLiveDiscovered = false,
  });

  final String id;
  final String areaId;
  final PlaceCategory category;
  final String nameEn;
  final String nameAr;
  final String summaryEn;
  final double lat;
  final double lng;
  final bool isHalal;
  final bool isVegetarian;
  final bool isSponsored;
  final String? sponsorLabel;
  final String? googlePlaceId;
  final String factEn;
  final String? hoursText;
  final DateTime? hoursLastChecked;
  final List<FactSource> sources;
  final String? photoUrl;
  final double? distanceM;
  final bool isLiveDiscovered;

  String? get formattedDistance {
    final d = distanceM;
    if (d == null) return null;
    if (d < 1000) return '${d.round()} m';
    return '${(d / 1000).toStringAsFixed(1)} km';
  }

  static const Duration hoursMaxAge = Duration(days: 7);

  bool areHoursStale(DateTime now) {
    if (hoursText == null || hoursLastChecked == null) return true;
    return now.difference(hoursLastChecked!) > hoursMaxAge;
  }

  /// Never display stale hours; return null so UI renders "Check before you go".
  String? visibleHours(DateTime now) => areHoursStale(now) ? null : hoursText;

  factory PlaceModel.fromJson(Map<String, dynamic> j) => PlaceModel(
        id: j['id'] as String,
        areaId: j['area_id'] as String,
        category: PlaceCategory.fromString(j['category'] as String),
        nameEn: j['name_en'] as String,
        nameAr: (j['name_ar'] as String?) ?? (j['name_en'] as String),
        summaryEn: j['summary_en'] as String,
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        isHalal: j['is_halal'] as bool? ?? false,
        isVegetarian: j['is_vegetarian'] as bool? ?? false,
        isSponsored: j['is_sponsored'] as bool? ?? false,
        sponsorLabel: j['sponsor_label'] as String?,
        googlePlaceId: j['google_place_id'] as String?,
        factEn: j['fact_en'] as String,
        hoursText: j['hours_text'] as String?,
        hoursLastChecked: j['hours_last_checked'] == null
            ? null
            : DateTime.parse(j['hours_last_checked'] as String),
        photoUrl: j['photo_url'] as String?,
        distanceM: (j['distance_m'] as num?)?.toDouble(),
        isLiveDiscovered: j['is_live_discovered'] as bool? ?? false,
        sources: (j['sources'] as List<dynamic>)
            .map((s) => FactSource.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'area_id': areaId,
        'category': category.name,
        'name_en': nameEn,
        'name_ar': nameAr,
        'summary_en': summaryEn,
        'lat': lat,
        'lng': lng,
        'is_halal': isHalal,
        'is_vegetarian': isVegetarian,
        'is_sponsored': isSponsored,
        'sponsor_label': sponsorLabel,
        'google_place_id': googlePlaceId,
        'fact_en': factEn,
        'hours_text': hoursText,
        'hours_last_checked': hoursLastChecked?.toIso8601String(),
        'photo_url': photoUrl,
        'distance_m': distanceM,
        'is_live_discovered': isLiveDiscovered,
        'sources': sources.map((s) => s.toJson()).toList(),
      };
}
