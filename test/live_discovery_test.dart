import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waynote/data/models/area.dart';
import 'package:waynote/data/models/place.dart';
import 'package:waynote/data/remote/live_area_discovery.dart';

void main() {
  test('LiveAreaDiscoveryService dynamically resolves ANY city on Earth without hardcoded data', () async {
    final mockClient = MockClient((req) async {
      final url = req.url.toString();
      if (url.contains('nominatim.openstreetmap.org')) {
        return http.Response(
          json.encode({
            'address': {'suburb': 'Shibuya', 'city': 'Tokyo', 'country': 'Japan'}
          }),
          200,
        );
      }
      if (url.contains('list=geosearch')) {
        return http.Response(
          json.encode({
            'query': {
              'geosearch': [
                {'pageid': 101, 'title': 'Shibuya Crossing', 'dist': 120},
                {'pageid': 102, 'title': 'Meiji Shrine', 'dist': 980},
              ]
            }
          }),
          200,
        );
      }
      if (url.contains('pageids=')) {
        return http.Response(
          json.encode({
            'query': {
              'pages': {
                '101': {
                  'pageid': 101,
                  'title': 'Shibuya Crossing',
                  'extract': 'A famous scramble intersection outside Shibuya Station.',
                  'coordinates': [{'lat': 35.6595, 'lon': 139.7005}],
                  'thumbnail': {'source': 'https://example.org/shibuya.jpg'},
                  'fullurl': 'https://en.wikipedia.org/wiki/Shibuya_Crossing'
                },
                '102': {
                  'pageid': 102,
                  'title': 'Meiji Shrine',
                  'extract': 'A historic Shinto shrine surrounded by quiet forest.',
                  'coordinates': [{'lat': 35.6764, 'lon': 139.6993}],
                  'fullurl': 'https://en.wikipedia.org/wiki/Meiji_Shrine'
                }
              }
            }
          }),
          200,
        );
      }
      if (url.contains('overpass')) {
        return http.Response(
          json.encode({
            'elements': [
              {
                'type': 'node',
                'id': 555,
                'lat': 35.6600,
                'lon': 139.7010,
                'tags': {
                  'name': 'Shibuya Roastery',
                  'amenity': 'cafe',
                  'diet:vegetarian': 'yes',
                  'opening_hours': '08:00-20:00'
                }
              }
            ]
          }),
          200,
        );
      }
      return http.Response(
        json.encode({
          'query': {
            'pages': {
              '1': {
                'title': 'Shibuya',
                'extract': 'Shibuya is a major commercial and cultural center in Tokyo.',
                'thumbnail': {'source': 'https://example.org/shibuya_area.jpg'},
                'fullurl': 'https://en.wikipedia.org/wiki/Shibuya'
              }
            }
          }
        }),
        200,
      );
    });

    final service = LiveAreaDiscoveryService(client: mockClient);
    final res = await service.discoverAt(const GeoPoint2D(35.6595, 139.7005));

    expect(res.districtName, 'Shibuya');
    expect(res.cityName, 'Tokyo');
    expect(res.countryName, 'Japan');
    expect(res.area.isLiveDiscovered, isTrue);
    expect(res.places.length, 3);
    expect(res.places.first.nameEn, 'Shibuya Crossing');
    expect(res.places.first.distanceM, lessThan(200));
    expect(res.places.any((p) => p.nameEn == 'Shibuya Roastery' && p.category == PlaceCategory.food), isTrue);
    expect(res.area.photoUrl, 'https://example.org/shibuya_area.jpg');
  });

  test('Category classifier uses word boundaries and filters embassies', () {
    expect(
      LiveAreaDiscoveryService.inferCategory(
        'Old Coastal Fort',
        'A small historic watchtower built near the harbor.',
      ),
      PlaceCategory.history,
    );
    expect(
      LiveAreaDiscoveryService.inferCategory(
        'Corner Bistro',
        'A small neighborhood cafe with outdoor seating.',
      ),
      PlaceCategory.food,
    );
    expect(
      LiveAreaDiscoveryService.inferCategory(
        'Abu Dhabi Mall',
        'A major shopping mall in central Abu Dhabi.',
      ),
      PlaceCategory.mall,
    );
    expect(LiveAreaDiscoveryService.isAdministrativeNoise('Embassy of Canada, Abu Dhabi'), isTrue);
    expect(LiveAreaDiscoveryService.isAdministrativeNoise('Consulate General of India'), isTrue);
    expect(LiveAreaDiscoveryService.isAdministrativeNoise('Abu Dhabi Music & Arts Foundation'), isFalse);
  });
}
