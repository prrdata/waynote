import '../data/models/area.dart';
import 'geometry.dart';

enum ArrivalDecisionKind {
  notify,
  suppressDwellPending,
  suppressCooldown,
  suppressDailyCap,
  suppressQuietHours,
  suppressPaused,
  suppressPermissionDenied,
  promptWeakGps,
  catchUpCollapsed,
  silentNoChange,
}

class LocalNotificationPayload {
  const LocalNotificationPayload({
    required this.areaId,
    required this.level,
    required this.title,
    required this.body,
    required this.generatedOffline,
  });

  final String areaId;
  final AreaLevel level;
  final String title;
  final String body;
  final bool generatedOffline;
}

class CatchUpCard {
  const CatchUpCard({
    required this.currentArea,
    required this.skippedCount,
    required this.message,
  });

  final AreaModel currentArea;
  final int skippedCount;
  final String message;
}

class ArrivalDecision {
  const ArrivalDecision({
    required this.kind,
    required this.reason,
    this.activeArea,
    this.notification,
    this.weakGpsCandidate,
    this.catchUpCard,
  });

  final ArrivalDecisionKind kind;
  final String reason;
  final AreaModel? activeArea;
  final LocalNotificationPayload? notification;
  final AreaModel? weakGpsCandidate;
  final CatchUpCard? catchUpCard;
}

class EngineConfig {
  const EngineConfig({
    this.minDwell = const Duration(minutes: 5),
    this.repeatCooldown = const Duration(days: 7),
    this.maxAlertsPerDay = 4,
    this.quietStartHour = 22,
    this.quietEndHour = 8,
    this.weakGpsThresholdM = 100.0,
    this.paused = false,
    this.quietHoursEnabled = true,
  });

  final Duration minDwell;
  final Duration repeatCooldown;
  final int maxAlertsPerDay;
  final int quietStartHour;
  final int quietEndHour;
  final double weakGpsThresholdM;
  final bool paused;
  final bool quietHoursEnabled;
}

class LocationObservation {
  const LocationObservation({
    required this.point,
    required this.accuracyM,
    required this.timestamp,
    this.speedMps = 0,
    this.permissionGranted = true,
    this.appWasForceClosed = false,
    this.missedAreaIds = const [],
    this.offline = false,
  });

  final GeoPoint2D point;
  final double accuracyM;
  final DateTime timestamp;
  final double speedMps;
  final bool permissionGranted;
  final bool appWasForceClosed;
  final List<String> missedAreaIds;
  final bool offline;
}

/// Pure, deterministic on-device rule engine.
/// Zero network calls, zero server GPS uploads, fully unit-testable.
class QuietArrivalEngine {
  QuietArrivalEngine({
    required this.areas,
    this.config = const EngineConfig(),
  });

  final List<AreaModel> areas;
  EngineConfig config;

  final Map<AreaLevel, String> _lastNotifiedByLevel = {};
  final Map<String, DateTime> _lastNotifiedAt = {};
  final List<DateTime> _dailyAlertTimestamps = [];
  final Map<String, DateTime> _dwellStartedAt = {};
  AreaModel? currentArea;

  bool _isQuietHour(DateTime ts) {
    if (!config.quietHoursEnabled) return false;
    final h = ts.hour;
    if (config.quietStartHour > config.quietEndHour) {
      return h >= config.quietStartHour || h < config.quietEndHour;
    }
    return h >= config.quietStartHour && h < config.quietEndHour;
  }

  void _pruneDailyWindow(DateTime now) {
    _dailyAlertTimestamps.removeWhere((t) => now.difference(t) >= const Duration(hours: 24));
  }

  void resetAll() {
    _lastNotifiedByLevel.clear();
    _lastNotifiedAt.clear();
    _dailyAlertTimestamps.clear();
    _dwellStartedAt.clear();
    currentArea = null;
  }

  /// Dynamically registers newly discovered live areas (e.g., outside pilot cities)
  /// without rebuilding the engine or losing cooldown/cap history.
  void registerAreaIfMissing(AreaModel area) {
    final idx = areas.indexWhere((a) => a.id == area.id);
    if (idx == -1) {
      areas.add(area);
    } else {
      areas[idx] = area;
    }
  }

  /// Export rule-engine memory so 7-day cooldown & 4/day cap survive restarts/force-close.
  Map<String, dynamic> exportState() => {
        'lastByLevel': _lastNotifiedByLevel.map((k, v) => MapEntry(k.name, v)),
        'lastAt': _lastNotifiedAt.map((k, v) => MapEntry(k, v.toIso8601String())),
        'daily': _dailyAlertTimestamps.map((t) => t.toIso8601String()).toList(),
      };

  void importState(Map<String, dynamic>? raw) {
    if (raw == null) return;
    _lastNotifiedByLevel.clear();
    _lastNotifiedAt.clear();
    _dailyAlertTimestamps.clear();

    final byLevel = raw['lastByLevel'];
    if (byLevel is Map) {
      byLevel.forEach((k, v) {
        if (k is String && v is String) {
          _lastNotifiedByLevel[AreaLevel.fromString(k)] = v;
        }
      });
    }
    final lastAt = raw['lastAt'];
    if (lastAt is Map) {
      lastAt.forEach((k, v) {
        if (k is String && v is String) {
          final parsed = DateTime.tryParse(v);
          if (parsed != null) _lastNotifiedAt[k] = parsed;
        }
      });
    }
    final daily = raw['daily'];
    if (daily is List) {
      for (final item in daily) {
        if (item is String) {
          final parsed = DateTime.tryParse(item);
          if (parsed != null) _dailyAlertTimestamps.add(parsed);
        }
      }
    }
  }

  ArrivalDecision process(LocationObservation obs) {
    if (!obs.permissionGranted) {
      return const ArrivalDecision(
        kind: ArrivalDecisionKind.suppressPermissionDenied,
        reason: 'Location permission denied — offer manual area picker.',
      );
    }

    final containing = findContainingAreas(obs.point, areas);
    if (containing.isEmpty) {
      // Clear dwell timers only for areas clearly outside hysteresis buffer
      _dwellStartedAt.removeWhere((areaId, _) {
        final area = areas.where((a) => a.id == areaId).firstOrNull;
        return area == null || isOutsideHysteresisBuffer(obs.point, area);
      });
      return const ArrivalDecision(
        kind: ArrivalDecisionKind.silentNoChange,
        reason: 'Outside tracked pilot boundaries.',
      );
    }

    // Clear stale dwell timers for districts left beyond their exit hysteresis buffer
    final activeIds = containing.map((a) => a.id).toSet();
    _dwellStartedAt.removeWhere((areaId, _) {
      if (activeIds.contains(areaId)) return false;
      final area = areas.where((a) => a.id == areaId).firstOrNull;
      return area == null || isOutsideHysteresisBuffer(obs.point, area);
    });

    final deepest = containing.last;
    currentArea = deepest;

    // 1. Force-close catch-up collapses missed events into ONE card, never a backlog.
    if (obs.appWasForceClosed && obs.missedAreaIds.isNotEmpty) {
      return ArrivalDecision(
        kind: ArrivalDecisionKind.catchUpCollapsed,
        reason: 'Collapsed ${obs.missedAreaIds.length} missed transitions into one card.',
        activeArea: deepest,
        catchUpCard: CatchUpCard(
          currentArea: deepest,
          skippedCount: obs.missedAreaIds.length,
          message:
              'While Waynote was closed, you passed through ${obs.missedAreaIds.length} areas. Showing only ${deepest.nameEn}.',
        ),
      );
    }

    // 2. Weak GPS — ask confirmation instead of guessing.
    if (obs.accuracyM > config.weakGpsThresholdM) {
      return ArrivalDecision(
        kind: ArrivalDecisionKind.promptWeakGps,
        reason: 'Horizontal accuracy ${obs.accuracyM.round()}m exceeds ${config.weakGpsThresholdM.round()}m threshold.',
        activeArea: deepest,
        weakGpsCandidate: deepest,
      );
    }

    // 3. Identify the HIGHEST level that changed (Country > City > District).
    AreaModel? highestChanged;
    for (final levelArea in containing) {
      if (_lastNotifiedByLevel[levelArea.level] != levelArea.id) {
        highestChanged = levelArea;
        break; // containing is sorted country -> city -> district
      }
    }

    if (highestChanged == null) {
      return ArrivalDecision(
        kind: ArrivalDecisionKind.silentNoChange,
        reason: 'All matching levels already active.',
        activeArea: deepest,
      );
    }

    // 4. Dwell check — filters highway drive-throughs and GPS jitter.
    final dwellStart = _dwellStartedAt.putIfAbsent(highestChanged.id, () => obs.timestamp);
    final elapsed = obs.timestamp.difference(dwellStart);
    final requiredDwell = Duration(seconds: max(config.minDwell.inSeconds, highestChanged.minDwellSec));
    if (elapsed < requiredDwell) {
      return ArrivalDecision(
        kind: ArrivalDecisionKind.suppressDwellPending,
        reason: 'Dwell ${elapsed.inSeconds}s / ${requiredDwell.inSeconds}s for ${highestChanged.nameEn}.',
        activeArea: deepest,
      );
    }

    // 5. Paused toggle silences alert while still updating UI state.
    if (config.paused) {
      return ArrivalDecision(
        kind: ArrivalDecisionKind.suppressPaused,
        reason: 'Alerts paused by user.',
        activeArea: deepest,
      );
    }

    // 6. Quiet hours check.
    if (_isQuietHour(obs.timestamp)) {
      return ArrivalDecision(
        kind: ArrivalDecisionKind.suppressQuietHours,
        reason: 'Quiet hours active — suppressed notification.',
        activeArea: deepest,
      );
    }

    // 7. 7-day repeat cooldown per area.
    final prev = _lastNotifiedAt[highestChanged.id];
    if (prev != null && obs.timestamp.difference(prev) < config.repeatCooldown) {
      _lastNotifiedByLevel[highestChanged.level] = highestChanged.id;
      return ArrivalDecision(
        kind: ArrivalDecisionKind.suppressCooldown,
        reason: '${highestChanged.nameEn} notified within 7-day cooldown.',
        activeArea: deepest,
      );
    }

    // 8. Daily cap (max 4/day).
    _pruneDailyWindow(obs.timestamp);
    if (_dailyAlertTimestamps.length >= config.maxAlertsPerDay) {
      return ArrivalDecision(
        kind: ArrivalDecisionKind.suppressDailyCap,
        reason: 'Daily cap (${config.maxAlertsPerDay}/day) reached.',
        activeArea: deepest,
      );
    }

    // Fire ONLY the highest changed level; mark lower levels as visited/seen so they
    // don't cascade immediately and returning to the origin district honors 7-day cooldown.
    for (final a in containing) {
      _lastNotifiedByLevel[a.level] = a.id;
      _lastNotifiedAt[a.id] = obs.timestamp;
    }
    _dwellStartedAt.remove(highestChanged.id);
    _dailyAlertTimestamps.add(obs.timestamp);

    final title = highestChanged.level == AreaLevel.country
        ? 'Welcome to ${highestChanged.nameEn}'
        : highestChanged.nameEn;
    final body = highestChanged.mustSee.isEmpty
        ? highestChanged.subtitleEn
        : '${highestChanged.subtitleEn}. Start with ${highestChanged.mustSee.first}.';

    return ArrivalDecision(
      kind: ArrivalDecisionKind.notify,
      reason: 'Fired Level ${highestChanged.level.rank} (${highestChanged.nameEn}); lower levels suppressed.',
      activeArea: deepest,
      notification: LocalNotificationPayload(
        areaId: highestChanged.id,
        level: highestChanged.level,
        title: title,
        body: obs.offline ? '$body (Offline pack)' : body,
        generatedOffline: true,
      ),
    );
  }
}

int max(int a, int b) => a >= b ? a : b;
