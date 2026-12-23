import 'fact.dart';

enum AreaLevel {
  country(1),
  city(2),
  district(3);

  const AreaLevel(this.rank);
  final int rank;

  static AreaLevel fromString(String value) {
    switch (value) {
      case 'country':
        return AreaLevel.country;
      case 'city':
        return AreaLevel.city;
      default:
        return AreaLevel.district;
    }
  }
}

class GeoPoint2D {
  const GeoPoint2D(this.lat, this.lng);
  final double lat;
  final double lng;
}

class AreaModel {
  const AreaModel({
    required this.id,
    required this.parentId,
    required this.level,
    required this.nameEn,
    required this.nameAr,
    required this.subtitleEn,
    required this.subtitleAr,
    required this.accentHexLight,
    required this.accentHexDark,
    required this.landmarkKey,
    required this.anchor,
    required this.entryRadiusM,
    required this.exitBufferM,
    required this.minDwellSec,
    required this.licenseClass,
    required this.polygon,
    required this.mustSee,
    required this.mustTry,
    required this.facts,
    this.customsEn,
    this.sceneryEn,
    this.photoUrl,
    this.isLiveDiscovered = false,
  });

  final String id;
  final String? parentId;
  final AreaLevel level;
  final String nameEn;
  final String nameAr;
  final String subtitleEn;
  final String subtitleAr;
  final String accentHexLight;
  final String accentHexDark;
  final String landmarkKey;
  final GeoPoint2D anchor;
  final int entryRadiusM;
  final int exitBufferM;
  final int minDwellSec;
  final String licenseClass;
  final List<GeoPoint2D> polygon; // [lat, lng] ring
  final List<String> mustSee;
  final List<String> mustTry;
  final List<FactRecord> facts;
  final String? customsEn;
  final String? sceneryEn;
  final String? photoUrl;
  final bool isLiveDiscovered;

  String displayName(bool isArabic) => isArabic && nameAr.isNotEmpty ? nameAr : nameEn;
  String displaySubtitle(bool isArabic) => isArabic && subtitleAr.isNotEmpty ? subtitleAr : subtitleEn;

  String get historyText => facts
      .where((f) => f.factType == 'history')
      .map((f) => f.claimText)
      .firstOrNull ?? '';

  FactRecord? get primaryHistoryFact =>
      facts.where((f) => f.factType == 'history').firstOrNull;

  factory AreaModel.fromJson(Map<String, dynamic> j) => AreaModel(
        id: j['id'] as String,
        parentId: j['parent_id'] as String?,
        level: AreaLevel.fromString(j['level'] as String),
        nameEn: j['name_en'] as String,
        nameAr: (j['name_ar'] as String?) ?? (j['name_en'] as String),
        subtitleEn: (j['subtitle_en'] as String?) ?? '',
        subtitleAr: (j['subtitle_ar'] as String?) ?? '',
        accentHexLight: j['accent_hex_light'] as String,
        accentHexDark: j['accent_hex_dark'] as String,
        landmarkKey: j['landmark_key'] as String,
        anchor: GeoPoint2D((j['anchor_lat'] as num).toDouble(), (j['anchor_lng'] as num).toDouble()),
        entryRadiusM: (j['entry_radius_m'] as num).toInt(),
        exitBufferM: (j['exit_buffer_m'] as num).toInt(),
        minDwellSec: (j['min_dwell_sec'] as num).toInt(),
        licenseClass: j['license_class'] as String,
        polygon: (j['polygon'] as List<dynamic>)
            .map((pt) => GeoPoint2D((pt[1] as num).toDouble(), (pt[0] as num).toDouble()))
            .toList(),
        mustSee: (j['must_see'] as List<dynamic>).cast<String>(),
        mustTry: (j['must_try'] as List<dynamic>).cast<String>(),
        customsEn: j['customs_en'] as String?,
        sceneryEn: j['scenery_en'] as String?,
        photoUrl: j['photo_url'] as String?,
        isLiveDiscovered: j['is_live_discovered'] as bool? ?? false,
        facts: ((j['facts'] as List<dynamic>?) ?? [])
            .map((f) => FactRecord.fromJson(f as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'parent_id': parentId,
        'level': level.name,
        'name_en': nameEn,
        'name_ar': nameAr,
        'subtitle_en': subtitleEn,
        'subtitle_ar': subtitleAr,
        'accent_hex_light': accentHexLight,
        'accent_hex_dark': accentHexDark,
        'landmark_key': landmarkKey,
        'anchor_lat': anchor.lat,
        'anchor_lng': anchor.lng,
        'entry_radius_m': entryRadiusM,
        'exit_buffer_m': exitBufferM,
        'min_dwell_sec': minDwellSec,
        'license_class': licenseClass,
        'polygon': polygon.map((pt) => [pt.lng, pt.lat]).toList(),
        'must_see': mustSee,
        'must_try': mustTry,
        'customs_en': customsEn,
        'scenery_en': sceneryEn,
        'photo_url': photoUrl,
        'is_live_discovered': isLiveDiscovered,
        'facts': facts.map((f) => f.toJson()).toList(),
      };
}
