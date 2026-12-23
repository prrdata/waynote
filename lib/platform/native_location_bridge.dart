import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import '../data/models/location_health.dart';
import '../engine/geofence_rotator.dart';

/// Platform bridge connecting Flutter to native Swift (`CLMonitor` + SLC + UserDefaults)
/// and Kotlin (`GeofencingClient` + `BOOT_COMPLETED` + SharedPreferences + Widget).
class NativeLocationBridge {
  static const MethodChannel _methods = MethodChannel('com.waynote.app/location');
  static const EventChannel _events = EventChannel('com.waynote.app/location_events');

  Future<LocationHealthSnapshot> getLocationHealth({required String fallbackPlatform}) async {
    try {
      final raw = await _methods.invokeMapMethod<String, dynamic>('getHealth');
      if (raw != null) {
        return LocationHealthSnapshot(
          permission: _parsePerm(raw['permission'] as String?),
          preciseLocation: raw['preciseLocation'] as bool? ?? true,
          lowPowerMode: raw['lowPowerMode'] as bool? ?? false,
          batteryOptimizationIgnored: raw['batteryOptimizationIgnored'] as bool? ?? true,
          samsungDeepSleepDetected: raw['samsungDeepSleepDetected'] as bool? ?? false,
          activeGeofenceCount: (raw['activeGeofenceCount'] as num?)?.toInt() ?? 0,
          osGeofenceLimit: (raw['osGeofenceLimit'] as num?)?.toInt() ?? (fallbackPlatform == 'Android' ? 100 : 20),
          platformName: raw['platform'] as String? ?? fallbackPlatform,
        );
      }
    } on MissingPluginException {
      // Expected in widget tests without native host.
    }
    return LocationHealthSnapshot(
      permission: LocationPermissionState.always,
      preciseLocation: true,
      lowPowerMode: false,
      batteryOptimizationIgnored: true,
      samsungDeepSleepDetected: false,
      activeGeofenceCount: 7,
      osGeofenceLimit: fallbackPlatform == 'Android' ? 100 : 20,
      platformName: fallbackPlatform,
    );
  }

  Future<void> syncGeofences(List<GeofenceSpec> fences) async {
    try {
      await _methods.invokeMethod('syncGeofences', {
        'fences': fences
            .map((f) => {
                  'id': f.identifier,
                  'lat': f.center.lat,
                  'lng': f.center.lng,
                  'radiusM': f.radiusM,
                  'isOuterRing': f.isOuterRefreshRing,
                })
            .toList(),
      });
    } on MissingPluginException {
      // No-op in headless tests.
    }
  }

  Future<void> updateWidgetSnapshot({
    required String areaName,
    required String subtitle,
    required String accentHex,
    required bool offline,
  }) async {
    try {
      await _methods.invokeMethod('updateWidget', {
        'areaName': areaName,
        'subtitle': subtitle,
        'accentHex': accentHex,
        'offline': offline,
      });
    } on MissingPluginException {
      // No-op in headless tests.
    }
  }

  Future<void> requestWhileUsing() async {
    try {
      await _methods.invokeMethod('requestWhileUsing');
    } on MissingPluginException {
      // No-op in headless widget tests without native host.
    }
  }

  Future<void> requestAlways() async {
    try {
      await _methods.invokeMethod('requestAlways');
    } on MissingPluginException {
      // No-op in headless widget tests without native host.
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      final ok = await _methods.invokeMethod<bool>('requestNotificationPermission');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> showLocalNotification({
    required String id,
    required String title,
    required String body,
    double delaySeconds = 0,
  }) async {
    try {
      await _methods.invokeMethod('showNotification', {
        'id': id,
        'title': title,
        'body': body,
        'delaySeconds': delaySeconds,
      });
    } on MissingPluginException {
      // No-op in headless widget tests without native host.
    }
  }

  Future<Map<String, dynamic>?> loadPersistedState() async {
    try {
      final raw = await _methods.invokeMethod<String>('loadState');
      if (raw == null || raw.isEmpty) return null;
      return json.decode(raw) as Map<String, dynamic>;
    } on MissingPluginException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> savePersistedState(Map<String, dynamic> state) async {
    try {
      await _methods.invokeMethod('saveState', {'json': json.encode(state)});
    } on MissingPluginException {
      // No-op in headless widget tests without native host.
    }
  }

  Future<void> clearPersistedState() async {
    try {
      await _methods.invokeMethod('clearState');
    } on MissingPluginException {
      // No-op in headless widget tests without native host.
    }
  }

  Future<void> openSystemSettings() async {
    try {
      await _methods.invokeMethod('openSettings');
    } on MissingPluginException {
      // No-op in headless widget tests without native host.
    }
  }

  /// Requests ONE low-power location fix (never continuous GPS).
  /// Returns {lat, lng, accuracyM} or null if permission denied / unavailable.
  Future<Map<String, double>?> getCurrentLocationOnce() async {
    try {
      final raw = await _methods.invokeMapMethod<String, dynamic>('getCurrentLocation');
      if (raw == null) return null;
      final lat = (raw['lat'] as num?)?.toDouble();
      final lng = (raw['lng'] as num?)?.toDouble();
      final acc = (raw['accuracyM'] as num?)?.toDouble() ?? 50.0;
      if (lat == null || lng == null) return null;
      return {'lat': lat, 'lng': lng, 'accuracyM': acc};
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Drains any background geofence entries recorded while the app was closed
  /// so Flutter collapses them into ONE calm catch-up card (never a backlog).
  Future<List<String>> consumeMissedAreaIds() async {
    try {
      final raw = await _methods.invokeListMethod<String>('consumeMissedAreas');
      return raw ?? const [];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Stream<Map<String, dynamic>> events() {
    return _events.receiveBroadcastStream().map((e) => Map<String, dynamic>.from(e as Map));
  }

  LocationPermissionState _parsePerm(String? raw) {
    switch (raw) {
      case 'always':
        return LocationPermissionState.always;
      case 'whileUsing':
        return LocationPermissionState.whileUsing;
      default:
        return LocationPermissionState.denied;
    }
  }
}
