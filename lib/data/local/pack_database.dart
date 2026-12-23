import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/area.dart';
import '../models/place.dart';

class WaynotePackStore {
  WaynotePackStore({
    required this.packVersion,
    required this.generatedAt,
    required this.attributions,
    required this.areas,
    required this.places,
  });

  final String packVersion;
  final DateTime generatedAt;
  final List<String> attributions;
  final List<AreaModel> areas;
  final List<PlaceModel> places;

  AreaModel areaById(String id) => areas.firstWhere((a) => a.id == id, orElse: () => areas.first);

  List<PlaceModel> placesForArea(AreaModel area) {
    if (area.level == AreaLevel.country) return places;
    if (area.level == AreaLevel.city) {
      final childIds = areas.where((a) => a.parentId == area.id).map((a) => a.id).toSet();
      return places.where((p) => childIds.contains(p.areaId)).toList();
    }
    return places.where((p) => p.areaId == area.id).toList();
  }

  static Future<WaynotePackStore> loadBundledPilot() async {
    final raw = await rootBundle.loadString('backend/pack_builder/uae_pilot_data.json');
    return fromJsonString(raw);
  }

  static WaynotePackStore fromJsonString(String raw) {
    final j = json.decode(raw) as Map<String, dynamic>;
    return WaynotePackStore(
      packVersion: j['pack_version'] as String,
      generatedAt: DateTime.parse(j['generated_at'] as String),
      attributions: (j['attributions'] as List<dynamic>).cast<String>(),
      areas: (j['areas'] as List<dynamic>)
          .map((a) => AreaModel.fromJson(a as Map<String, dynamic>))
          .toList(),
      places: (j['places'] as List<dynamic>)
          .map((p) => PlaceModel.fromJson(p as Map<String, dynamic>))
          .toList(),
    );
  }
}
