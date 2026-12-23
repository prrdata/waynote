enum LocationPermissionState {
  always,
  whileUsing,
  denied,
}

class LocationHealthSnapshot {
  const LocationHealthSnapshot({
    required this.permission,
    required this.preciseLocation,
    required this.lowPowerMode,
    required this.batteryOptimizationIgnored,
    required this.samsungDeepSleepDetected,
    required this.activeGeofenceCount,
    required this.osGeofenceLimit,
    required this.platformName,
  });

  final LocationPermissionState permission;
  final bool preciseLocation;
  final bool lowPowerMode;
  final bool batteryOptimizationIgnored;
  final bool samsungDeepSleepDetected;
  final int activeGeofenceCount;
  final int osGeofenceLimit;
  final String platformName;

  bool get isHealthy =>
      permission == LocationPermissionState.always &&
      preciseLocation &&
      !samsungDeepSleepDetected &&
      (platformName == 'iOS' || batteryOptimizationIgnored);

  List<String> get plainInstructions {
    final steps = <String>[];
    if (permission != LocationPermissionState.always) {
      steps.add(
        platformName == 'iOS'
            ? 'Settings → Waynote → Location → choose "Always" so arrival notes work quietly without opening the app. Or pick areas manually.'
            : 'Settings → Apps → Waynote → Permissions → Location → Allow all the time.',
      );
    }
    if (!preciseLocation) {
      steps.add(
        'Enable Precise Location so neighboring districts like Corniche, Al Reem, and Saadiyat stay accurate.',
      );
    }
    if (samsungDeepSleepDetected) {
      steps.add(
        'Samsung Galaxy One UI: Settings → Battery → Background usage limits → Never sleeping apps → add Waynote.',
      );
    } else if (platformName == 'Android' && !batteryOptimizationIgnored) {
      steps.add(
        'Settings → Apps → Waynote → Battery → choose Unrestricted to prevent delayed geofence wakes.',
      );
    }
    if (lowPowerMode) {
      steps.add(
        'Low Power Mode is on. Region monitoring stays active without continuous GPS, though arrival alerts may arrive a few minutes late.',
      );
    }
    return steps;
  }
}
