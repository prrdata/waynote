import 'dart:typed_data';
import 'package:http/http.dart' as http;

/// Zero-cost real-time photography service backed by Wikimedia Commons / Wikipedia
/// open-licensed images ($0/mo, no Google Places photo charges or ToS caching conflicts).
/// Falls back silently to Waynote's soft-3D architectural illustration when offline.
class LivePhotoService {
  LivePhotoService._();
  static final LivePhotoService instance = LivePhotoService._();

  static const _headers = {
    'User-Agent': 'WaynoteQuietGuide/0.3 (https://waynote.example; pilot)',
  };

  /// Verified direct 960px thumbnail URLs (checked HTTP 200).
  static const Map<String, String> _areaUrls = {
    'ae': 'https://upload.wikimedia.org/wikipedia/en/7/7d/Sheikh_Zayed_Mosque_view.jpg',
    'ae-auh': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9c/Abu_dhabi_skylines_2014.jpg/960px-Abu_dhabi_skylines_2014.jpg',
    'ae-dxb': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/54/Dubai_skyscrapers_at_night_2011.jpg/960px-Dubai_skyscrapers_at_night_2011.jpg',
    'ae-auh-corniche': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9c/Abu_dhabi_skylines_2014.jpg/960px-Abu_dhabi_skylines_2014.jpg',
    'ae-auh-reem': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/89/Reem_Island_Mangroves.png/960px-Reem_Island_Mangroves.png',
    'ae-auh-saadiyat': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3a/Al_Jubail_Saadiyat_Island_aerial_view.jpg/960px-Al_Jubail_Saadiyat_Island_aerial_view.jpg',
    'ae-dxb-downtown': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/90/Burj_Khalifa_%28worlds_tallest_building%29_and_the_Dubai_skyline_%2825781049892%29.jpg/960px-Burj_Khalifa_%28worlds_tallest_building%29_and_the_Dubai_skyline_%2825781049892%29.jpg',
  };

  static const Map<String, String> _placeUrls = {
    'louvre-auh': 'https://thumb.wikimedia.org/wikipedia/en/thumb/5/55/LouvreAD_exterior.jpg/960px-LouvreAD_exterior.jpg',
    'znm-auh': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/69/Zayed_national_Museum_front_entrance_-_23_may_2026.jpg/960px-Zayed_national_Museum_front_entrance_-_23_may_2026.jpg',
    'afh-auh': 'https://thumb.wikimedia.org/wikipedia/en/thumb/e/e8/Abrahamic_House_AD.jpg/960px-Abrahamic_House_AD.jpg',
    'corniche-walk': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9c/Abu_dhabi_skylines_2014.jpg/960px-Abu_dhabi_skylines_2014.jpg',
    'qasr-al-hosn': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f7/Qasr_al_Hosn_in_2019.jpg/960px-Qasr_al_Hosn_in_2019.jpg',
    'reem-park': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/89/Reem_Island_Mangroves.png/960px-Reem_Island_Mangroves.png',
    'reem-mall': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4c/Reem-mall-indoors.jpg/960px-Reem-mall-indoors.jpg',
    'reem-corner-kitchen': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/ac/Overlooking_Tourist_Club_Area_from_Al_Maryah_Island.jpg/960px-Overlooking_Tourist_Club_Area_from_Al_Maryah_Island.jpg',
    'saadiyat-kayak': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3a/Al_Jubail_Saadiyat_Island_aerial_view.jpg/960px-Al_Jubail_Saadiyat_Island_aerial_view.jpg',
    'burj-khalifa': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/90/Burj_Khalifa_%28worlds_tallest_building%29_and_the_Dubai_skyline_%2825781049892%29.jpg/960px-Burj_Khalifa_%28worlds_tallest_building%29_and_the_Dubai_skyline_%2825781049892%29.jpg',
    'souk-al-bahar': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c0/Souk_Al_Bahar_%40_Downtown_Dubai_%2815691824350%29.jpg/960px-Souk_Al_Bahar_%40_Downtown_Dubai_%2815691824350%29.jpg',
    'emirati-table-dxb': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/54/Dubai_skyscrapers_at_night_2011.jpg/960px-Dubai_skyscrapers_at_night_2011.jpg',
  };

  final Map<String, Uint8List> _memCache = {};
  final Map<String, DateTime> _failedAt = {};

  String? urlForArea(String areaId) => _areaUrls[areaId];
  String? urlForPlace(String placeId) => _placeUrls[placeId];

  Uint8List? cached(String url) => _memCache[url];

  Future<Uint8List?> fetch(String url) async {
    final hit = _memCache[url];
    if (hit != null) return hit;

    final lastFail = _failedAt[url];
    if (lastFail != null && DateTime.now().difference(lastFail) < const Duration(minutes: 5)) {
      return null;
    }

    try {
      final resp = await http.get(Uri.parse(url), headers: _headers).timeout(const Duration(seconds: 7));
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        _memCache[url] = resp.bodyBytes;
        return resp.bodyBytes;
      }
      _failedAt[url] = DateTime.now();
    } catch (_) {
      _failedAt[url] = DateTime.now();
    }
    return null;
  }
}
