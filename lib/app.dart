import 'dart:async';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'core/l10n/strings.dart';
import 'core/layout/device_adaptive.dart';
import 'core/theme/calm_themes.dart';
import 'core/theme/waynote_tokens.dart';
import 'data/local/pack_database.dart';
import 'data/models/area.dart';
import 'data/models/journal_entry.dart';
import 'data/models/location_health.dart';
import 'data/models/place.dart';
import 'data/models/trip.dart';
import 'data/remote/live_area_discovery.dart';
import 'engine/geofence_rotator.dart';
import 'engine/rule_engine.dart';
import 'engine/trip_reminders.dart';
import 'features/area/area_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/journal/journal_screen.dart';
import 'features/map/curated_map_screen.dart';
import 'features/place/place_detail_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/trips/trips_screen.dart';
import 'platform/native_location_bridge.dart';
import 'simulator/simulator_screen.dart';
import 'widgets/area_picker_sheet.dart';

/// Waynote v0.3 — 5 serene tabs: Now · Explore · Map · Journal · You
/// (Miller's Law: fewer, calmer choices; depth tucked cleanly inside progressive sheets.)
class WaynoteApp extends StatefulWidget {
  const WaynoteApp({super.key, required this.store});
  final WaynotePackStore store;

  @override
  State<WaynoteApp> createState() => _WaynoteAppState();
}

class _WaynoteAppState extends State<WaynoteApp> {
  final _bridge = NativeLocationBridge();
  final _discovery = LiveAreaDiscoveryService();
  StreamSubscription<Map<String, dynamic>>? _eventSub;

  int _tabIndex = 0;
  String _activeAreaId = 'ae-auh-saadiyat';
  CalmThemeId _themeId = CalmThemeId.sandstone;
  AppearancePref _appearance = AppearancePref.system;
  bool _paused = false;
  bool _quietHours = true;
  bool _halalOnly = true;
  bool _vegOnly = false;
  bool _isArabic = false;
  bool _isLocating = false;
  LiveDiscoveryResult? _liveResult;
  late QuietArrivalEngine _engine;
  String? _catchUpMessage;
  String? _weakGpsAreaName;
  Set<String> _savedIds = {};
  List<JournalEntry> _journalEntries = [];
  final List<Map<String, String>> _pendingReports = [];
  PlaceModel? _mapFocusPlace;
  AreaModel? _mapFocusArea;
  String? _selectedExplorePlaceId;
  late LocationHealthSnapshot _health;
  late List<TripModel> _trips;

  @override
  void initState() {
    super.initState();
    _engine = QuietArrivalEngine(areas: [...widget.store.areas]);
    final isIos = Platform.isIOS;
    _health = LocationHealthSnapshot(
      permission: LocationPermissionState.always,
      preciseLocation: true,
      lowPowerMode: false,
      batteryOptimizationIgnored: true,
      samsungDeepSleepDetected: false,
      activeGeofenceCount: widget.store.areas.length,
      osGeofenceLimit: isIos ? 20 : 100,
      platformName: isIos ? 'iOS' : 'Android',
    );
    _trips = [
      TripModel(
        id: 'trip-auh',
        destinationCity: 'Abu Dhabi',
        packRegionId: 'ae-auh',
        scheduledArrival: DateTime.utc(2026, 12, 26, 17, 30),
        packDownloaded: true,
        lastUpdated: widget.store.generatedAt,
      ),
    ];
    _hydrateStateAndNative();
    _listenNativeEvents();
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  void _listenNativeEvents() {
    try {
      _eventSub = _bridge.events().listen((event) {
        final type = event['type'];
        if (type == 'health_changed' || type == 'refresh_ring') {
          _refreshNativeHealthAndFences();
          if (type == 'health_changed') _discoverFromCurrentLocation();
        } else if (type == 'region_enter' || type == 'slc') {
          final lat = (event['lat'] as num?)?.toDouble();
          final lng = (event['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            _discoverAtPoint(GeoPoint2D(lat, lng), accuracyM: (event['accuracyM'] as num?)?.toDouble() ?? 30);
          } else {
            _discoverFromCurrentLocation();
          }
        }
      }, onError: (_) {});
    } catch (_) {
      // No native EventChannel inside headless widget tests.
    }
  }

  Future<void> _discoverFromCurrentLocation({BuildContext? feedbackContext}) async {
    if (_isLocating) return;
    final messenger = feedbackContext != null ? ScaffoldMessenger.maybeOf(feedbackContext) : null;
    setState(() => _isLocating = true);
    try {
      final fix = await _bridge.getCurrentLocationOnce();
      if (fix == null) {
        messenger?.showSnackBar(
          const SnackBar(content: Text('Enable Location in You → Set up to load live nearby places automatically.')),
        );
        return;
      }
      await _discoverAtPoint(
        GeoPoint2D(fix['lat']!, fix['lng']!),
        accuracyM: fix['accuracyM'] ?? 30,
        messenger: messenger,
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _syncEngineConfig() {
    _engine.config = EngineConfig(
      paused: _paused,
      quietHoursEnabled: _quietHours,
    );
  }

  Future<void> _discoverAtPoint(
    GeoPoint2D point, {
    double accuracyM = 30,
    ScaffoldMessengerState? messenger,
    List<String> missedAreaIds = const [],
  }) async {
    final res = await _discovery.discoverAt(point, isArabic: _isArabic, accuracyM: accuracyM);
    if (!mounted) return;

    // Route every live fix through QuietArrivalEngine (dwell, 7d cooldown, 4/day cap,
    // quiet hours, pause, highest-level-only, weak GPS prompt, & single catch-up card).
    _syncEngineConfig();
    _engine.registerAreaIfMissing(res.area);
    final decision = _engine.process(
      LocationObservation(
        point: point,
        accuracyM: accuracyM,
        timestamp: DateTime.now().toUtc(),
        permissionGranted: _health.permission != LocationPermissionState.denied,
        appWasForceClosed: missedAreaIds.isNotEmpty,
        missedAreaIds: missedAreaIds,
        offline: res.places.isEmpty,
      ),
    );

    setState(() {
      _liveResult = res;
      _activeAreaId = res.area.id;
      _mapFocusArea = res.area;
      if (decision.kind == ArrivalDecisionKind.promptWeakGps) {
        _weakGpsAreaName = res.districtName;
      } else {
        _weakGpsAreaName = null;
      }
      if (decision.kind == ArrivalDecisionKind.catchUpCollapsed && decision.catchUpCard != null) {
        _catchUpMessage = decision.catchUpCard!.message;
      }
    });

    if (decision.kind == ArrivalDecisionKind.notify && decision.notification != null) {
      await _bridge.showLocalNotification(
        id: 'arrival-${decision.notification!.areaId}',
        title: decision.notification!.title,
        body: decision.notification!.body,
      );
    }

    await _persistState();
    messenger?.showSnackBar(
      SnackBar(content: Text('Found ${res.places.length} real places around ${res.districtName}.')),
    );
  }

  Future<void> _hydrateStateAndNative() async {
    final saved = await _bridge.loadPersistedState();
    if (saved != null && mounted) {
      setState(() {
        _activeAreaId = (saved['activeAreaId'] as String?) ?? _activeAreaId;
        _themeId = CalmThemeId.fromName(saved['themeId'] as String?);
        _appearance = AppearancePref.fromName(saved['appearance'] as String?);
        _paused = (saved['paused'] as bool?) ?? _paused;
        _quietHours = (saved['quietHours'] as bool?) ?? _quietHours;
        _halalOnly = (saved['halalOnly'] as bool?) ?? _halalOnly;
        _vegOnly = (saved['vegOnly'] as bool?) ?? _vegOnly;
        _isArabic = (saved['isArabic'] as bool?) ?? _isArabic;
        final list = saved['savedIds'];
        if (list is List) {
          _savedIds = list.map((e) => e.toString()).toSet();
        }
        final jList = saved['journalEntries'];
        if (jList is List) {
          _journalEntries = jList
              .whereType<Map>()
              .map((m) => JournalEntry.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
        // Restore last live discovered area & places so Airplane Mode stays rich offline.
        final cachedLive = saved['lastLiveCache'];
        if (cachedLive is Map) {
          try {
            final area = AreaModel.fromJson(Map<String, dynamic>.from(cachedLive['area'] as Map));
            final places = (cachedLive['places'] as List<dynamic>)
                .map((p) => PlaceModel.fromJson(Map<String, dynamic>.from(p as Map)))
                .toList();
            _liveResult = LiveDiscoveryResult(
              area: area,
              places: places,
              countryName: (cachedLive['countryName'] as String?) ?? '',
              cityName: (cachedLive['cityName'] as String?) ?? '',
              districtName: (cachedLive['districtName'] as String?) ?? area.nameEn,
              fetchedAt: DateTime.tryParse((cachedLive['fetchedAt'] as String?) ?? '') ?? DateTime.now().toUtc(),
              sourceCountLabel: (cachedLive['sourceCountLabel'] as String?) ?? 'Offline cache',
            );
          } catch (_) {
            // Fall back cleanly to bundled offline pilot pack.
          }
        }
      });
      _engine.importState(saved['engineState'] is Map ? Map<String, dynamic>.from(saved['engineState'] as Map) : null);
      _syncEngineConfig();
    }
    await _refreshNativeHealthAndFences();

    // Check if native OS queued background transitions while app was closed -> ONE catch-up card.
    final missed = await _bridge.consumeMissedAreaIds();
    if (missed.isNotEmpty && mounted) {
      setState(() {
        _catchUpMessage =
            'While Waynote was closed, you moved past ${missed.length} area${missed.length == 1 ? '' : 's'}. Showing only your current area.';
      });
    }

    // Automatically discover nearest real area/places when location permission is already granted.
    if (_health.permission != LocationPermissionState.denied) {
      await _discoverFromCurrentLocation();
    }
  }

  Future<void> _persistState() async {
    await _bridge.savePersistedState({
      'activeAreaId': _activeAreaId,
      'themeId': _themeId.name,
      'appearance': _appearance.name,
      'paused': _paused,
      'quietHours': _quietHours,
      'halalOnly': _halalOnly,
      'vegOnly': _vegOnly,
      'isArabic': _isArabic,
      'savedIds': _savedIds.toList(),
      'journalEntries': _journalEntries.map((e) => e.toJson()).toList(),
      'engineState': _engine.exportState(),
      if (_liveResult != null)
        'lastLiveCache': {
          'area': _liveResult!.area.toJson(),
          'places': _liveResult!.places.map((p) => p.toJson()).toList(),
          'countryName': _liveResult!.countryName,
          'cityName': _liveResult!.cityName,
          'districtName': _liveResult!.districtName,
          'fetchedAt': _liveResult!.fetchedAt.toIso8601String(),
          'sourceCountLabel': _liveResult!.sourceCountLabel,
        },
      'pendingReportCount': _pendingReports.length,
    });
    final area = _currentArea;
    await _bridge.updateWidgetSnapshot(
      areaName: area.displayName(_isArabic),
      subtitle: area.mustSee.isEmpty ? area.subtitleEn : area.mustSee.first,
      accentHex: area.accentHexLight,
      offline: false,
    );
  }

  Future<void> _refreshNativeHealthAndFences() async {
    final area = _currentArea;
    final isIos = Platform.isIOS;
    final fences = GeofenceRotator.plan(
      currentPosition: area.anchor,
      allAreas: widget.store.areas,
      isIos: isIos,
    );
    await _bridge.syncGeofences(fences);
    await _bridge.updateWidgetSnapshot(
      areaName: area.displayName(_isArabic),
      subtitle: area.mustSee.isEmpty ? area.subtitleEn : area.mustSee.first,
      accentHex: area.accentHexLight,
      offline: false,
    );
    final snap = await _bridge.getLocationHealth(fallbackPlatform: isIos ? 'iOS' : 'Android');
    if (mounted) setState(() => _health = snap);
  }

  void _updateAndSave(VoidCallback mutate) {
    setState(mutate);
    _persistState();
  }

  void _addJournalEntry(BuildContext ctx, JournalEntry entry) {
    _updateAndSave(() => _journalEntries = [entry, ..._journalEntries]);
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(content: Text('Saved quietly to your journal (${entry.mood.label}).')),
    );
  }

  void _openPlace(BuildContext sheetContext, PlaceModel place, Color accent, WaynoteStrings strings) {
    showModalBottomSheet<void>(
      context: sheetContext,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => PlaceDetailSheet(
        place: place,
        accent: accent,
        saved: _savedIds.contains(place.id),
        strings: strings,
        onToggleSave: () => _updateAndSave(() {
          if (!_savedIds.add(place.id)) _savedIds.remove(place.id);
        }),
        onViewOnMap: () => setState(() {
          _mapFocusPlace = place;
          _mapFocusArea = null;
          _tabIndex = 2;
        }),
        onAddJournalEntry: (entry) => _addJournalEntry(sheetContext, entry),
        onSubmitMistake: (cat, note) {
          _pendingReports.add({'subject': place.id, 'category': cat, 'note': note});
          _persistState();
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _openTrips(BuildContext navCtx, Color accent) {
    Navigator.of(navCtx).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Trip Mode')),
          body: TripsScreen(
            trips: _trips,
            accent: accent,
            onRefreshPack: (id) => setState(() {
              _trips = _trips
                  .map((t) => t.id == id ? t.copyWith(packDownloaded: true, lastUpdated: DateTime.now().toUtc()) : t)
                  .toList();
            }),
            onAddTrip: (dest, packRegionId) async {
              final trip = TripModel(
                id: 'trip-${DateTime.now().millisecondsSinceEpoch}',
                destinationCity: dest,
                packRegionId: packRegionId,
                scheduledArrival: DateTime.now().toUtc().add(const Duration(days: 2)),
                packDownloaded: packRegionId == 'ae-auh',
                lastUpdated: widget.store.generatedAt,
              );
              setState(() => _trips = [trip, ..._trips]);
              // Auto-schedule delay-safe fallback reminder ("Whenever you land...").
              await _bridge.requestNotificationPermission();
              await _bridge.showLocalNotification(
                id: 'trip-fallback-${trip.id}',
                title: TripReminderCopy.titleFor(trip.destinationCity),
                body: TripReminderCopy.bodyFor(city: trip.destinationCity, packReady: trip.packDownloaded),
                delaySeconds: 172800,
              );
            },
            onScheduleReminder: (trip) async {
              await _bridge.requestNotificationPermission();
              await _bridge.showLocalNotification(
                id: 'trip-${trip.id}',
                title: TripReminderCopy.titleFor(trip.destinationCity),
                body: TripReminderCopy.bodyFor(city: trip.destinationCity, packReady: trip.packDownloaded),
                delaySeconds: 2,
              );
            },
          ),
        ),
      ),
    );
  }

  AreaModel get _currentArea =>
      (_liveResult != null && _liveResult!.area.id == _activeAreaId)
          ? _liveResult!.area
          : widget.store.areaById(_activeAreaId);

  List<PlaceModel> get _allAvailablePlaces =>
      _liveResult != null && _liveResult!.places.isNotEmpty
          ? _liveResult!.places
          : widget.store.places;

  List<AreaModel> get _allAvailableAreas =>
      _liveResult != null
          ? [_liveResult!.area, ...widget.store.areas]
          : widget.store.areas;

  @override
  Widget build(BuildContext context) {
    final area = _currentArea;
    final availablePlaces = _allAvailablePlaces;
    final availableAreas = _allAvailableAreas;
    final strings = WaynoteStrings(_isArabic);
    final colors = CalmThemeColors.forPreset(
      _themeId,
      cityAccentLightHex: area.accentHexLight,
      cityAccentDarkHex: area.accentHexDark,
    );

    final lightTheme = ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: colors.bgLight,
      colorScheme: ColorScheme.fromSeed(seedColor: colors.accentLight),
      useMaterial3: true,
    );
    final darkTheme = ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: colors.bgDark,
      colorScheme: ColorScheme.fromSeed(brightness: Brightness.dark, seedColor: colors.accentDark),
      useMaterial3: true,
    );

    return MaterialApp(
      title: strings.appName,
      themeMode: _appearance.themeMode,
      theme: lightTheme,
      darkTheme: darkTheme,
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final p = WaynotePalette.of(context);
          final accent = isDark ? colors.accentDark : colors.accentLight;
          final dualPane = AdaptiveLayout.useDualPane(context);
          final gap = AdaptiveLayout.hingeGap(context) ?? 12;

          final exploreCandidates = availablePlaces.where((pl) {
            if (_halalOnly && !pl.isHalal) return false;
            if (_vegOnly && !pl.isVegetarian) return false;
            return true;
          }).toList();
          final selectedExplorePlace = exploreCandidates
                  .where((pl) => pl.id == _selectedExplorePlaceId)
                  .firstOrNull ??
              exploreCandidates.firstOrNull ??
              availablePlaces.firstOrNull;

          final areaWidget = AreaScreen(
            area: area,
            nearbyPlaces: area.isLiveDiscovered ? availablePlaces : widget.store.placesForArea(area),
            allPlaces: availablePlaces,
            savedIds: _savedIds,
            strings: strings,
            accent: accent,
            paused: _paused,
            offline: false,
            lastUpdatedLabel: area.isLiveDiscovered ? 'Live · OpenStreetMap & Wikipedia' : 'Offline pack ${widget.store.packVersion}',
            isLocating: _isLocating,
            onLocateMe: () => _discoverFromCurrentLocation(feedbackContext: context),
            catchUpMessage: _catchUpMessage,
            onDismissCatchUp: () => setState(() => _catchUpMessage = null),
            weakGpsAreaName: _weakGpsAreaName,
            onConfirmWeakGps: () => setState(() => _weakGpsAreaName = null),
            onTogglePause: () => _updateAndSave(() {
              _paused = !_paused;
              _syncEngineConfig();
            }),
            onToggleSave: (id) => _updateAndSave(() {
              if (!_savedIds.add(id)) _savedIds.remove(id);
            }),
            onOpenPlace: (pl) => _openPlace(context, pl, accent, strings),
            onShowAreaOnMap: (target) => setState(() {
              _mapFocusArea = target;
              _mapFocusPlace = null;
              _tabIndex = 2;
            }),
            onAddJournalEntry: (entry) => _addJournalEntry(context, entry),
            onPickManualArea: () => showAreaPickerSheet(
              context,
              areas: availableAreas,
              isArabic: _isArabic,
              accent: accent,
              onPick: (picked) => _updateAndSave(() {
                _activeAreaId = picked.id;
                if (!picked.isLiveDiscovered) _liveResult = null;
              }),
            ),
            onSubmitMistake: (subject, cat, note) {
              _pendingReports.add({'subject': subject, 'category': cat, 'note': note});
              _persistState();
            },
          );

          final exploreWidget = ExploreScreen(
            places: availablePlaces,
            savedIds: _savedIds,
            accent: accent,
            halalOnly: _halalOnly,
            vegOnly: _vegOnly,
            strings: strings,
            selectedPlaceId: dualPane ? selectedExplorePlace?.id : null,
            onToggleSave: (id) => _updateAndSave(() {
              if (!_savedIds.add(id)) _savedIds.remove(id);
            }),
            onOpenPlace: (pl) {
              if (dualPane) {
                setState(() => _selectedExplorePlaceId = pl.id);
              } else {
                _openPlace(context, pl, accent, strings);
              }
            },
          );

          Widget buildMapWidget({required bool compact}) => CuratedMapScreen(
                areas: availableAreas,
                places: availablePlaces,
                accent: accent,
                strings: strings,
                compact: compact,
                focusPlace: _mapFocusPlace,
                focusArea: _mapFocusArea,
                onFocusHandled: () {
                  _mapFocusPlace = null;
                  _mapFocusArea = null;
                },
                onOpenPlace: (pl) => _openPlace(context, pl, accent, strings),
                onAddJournalEntry: (entry) => _addJournalEntry(context, entry),
              );

          final journalWidget = JournalScreen(
            currentArea: area,
            entries: _journalEntries,
            accent: accent,
            hideComposerPrompt: dualPane,
            onAddEntry: (entry) => _addJournalEntry(context, entry),
            onDeleteEntry: (id) => _updateAndSave(
              () => _journalEntries = _journalEntries.where((e) => e.id != id).toList(),
            ),
          );

          final settingsWidget = SettingsScreen(
            health: _health,
            strings: strings,
            accent: accent,
            selectedTheme: _themeId,
            appearance: _appearance,
            paused: _paused,
            quietHours: _quietHours,
            halalOnly: _halalOnly,
            vegOnly: _vegOnly,
            isArabic: _isArabic,
            tripCount: _trips.length,
            journalCount: _journalEntries.length,
            twoColumn: dualPane,
            onSelectTheme: (t) => _updateAndSave(() => _themeId = t),
            onSelectAppearance: (m) => _updateAndSave(() => _appearance = m),
            onTogglePause: () => _updateAndSave(() {
              _paused = !_paused;
              _syncEngineConfig();
            }),
            onToggleQuietHours: () => _updateAndSave(() {
              _quietHours = !_quietHours;
              _syncEngineConfig();
            }),
            onToggleHalal: () => _updateAndSave(() => _halalOnly = !_halalOnly),
            onToggleVeg: () => _updateAndSave(() => _vegOnly = !_vegOnly),
            onToggleArabic: () => _updateAndSave(() => _isArabic = !_isArabic),
            onOpenTrips: () => _openTrips(context, accent),
            onPickManualArea: () => showAreaPickerSheet(
              context,
              areas: widget.store.areas,
              isArabic: _isArabic,
              accent: accent,
              onPick: (picked) => _updateAndSave(() {
                _activeAreaId = picked.id;
                _tabIndex = 0;
              }),
            ),
            onDeleteLocalData: () async {
              await _bridge.clearPersistedState();
              _engine.resetAll();
              setState(() {
                _liveResult = null;
                _catchUpMessage = null;
                _weakGpsAreaName = null;
                _savedIds.clear();
                _journalEntries.clear();
                _pendingReports.clear();
              });
            },
            onOpenOsSettings: () => _bridge.openSystemSettings(),
            onGrantAlways: () async {
              await _bridge.requestWhileUsing();
              await _bridge.requestAlways();
              await _bridge.requestNotificationPermission();
              await _refreshNativeHealthAndFences();
            },
            onOpenSimulator: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SimulatorScreen(
                  areas: widget.store.areas,
                  accent: accent,
                  onTriggerNotification: (title, body) async {
                    await _bridge.showLocalNotification(
                      id: 'sim-${DateTime.now().millisecondsSinceEpoch}',
                      title: title,
                      body: body,
                    );
                  },
                ),
              ),
            ),
          );

          // Purposeful per-tab layouts for unfolded iPhone Duo (never repeating Map on every tab).
          final Widget body;
          if (!dualPane) {
            body = [areaWidget, exploreWidget, buildMapWidget(compact: false), journalWidget, settingsWidget][_tabIndex];
          } else {
            switch (_tabIndex) {
              case 0:
                body = Row(
                  children: [
                    Expanded(flex: 10, child: areaWidget),
                    SizedBox(width: gap),
                    Expanded(
                      flex: 11,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 10, 12, 12),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: p.line),
                          ),
                          child: buildMapWidget(compact: true),
                        ),
                      ),
                    ),
                  ],
                );
              case 1:
                body = Row(
                  children: [
                    Expanded(flex: 10, child: exploreWidget),
                    SizedBox(width: gap),
                    Expanded(
                      flex: 11,
                      child: selectedExplorePlace == null
                          ? Center(child: Text('Select a place to inspect', style: TextStyle(color: p.inkTertiary)))
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(0, 12, 16, 96),
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: p.surface,
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(color: p.line),
                                  ),
                                  child: PlaceDetailContent(
                                    place: selectedExplorePlace,
                                    accent: accent,
                                    saved: _savedIds.contains(selectedExplorePlace.id),
                                    strings: strings,
                                    onToggleSave: () => _updateAndSave(() {
                                      if (!_savedIds.add(selectedExplorePlace.id)) {
                                        _savedIds.remove(selectedExplorePlace.id);
                                      }
                                    }),
                                    onViewOnMap: () => setState(() {
                                      _mapFocusPlace = selectedExplorePlace;
                                      _mapFocusArea = null;
                                      _tabIndex = 2;
                                    }),
                                    onAddJournalEntry: (entry) => _addJournalEntry(context, entry),
                                    onSubmitMistake: (cat, note) {
                                      _pendingReports.add({'subject': selectedExplorePlace.id, 'category': cat, 'note': note});
                                      _persistState();
                                    },
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                );
              case 2:
                // Full-bleed panoramic map across the entire unfolded screen
                body = buildMapWidget(compact: false);
              case 3:
                // Serene book-style Journal spread: timeline on left, diary writing pane on right
                body = Row(
                  children: [
                    Expanded(flex: 10, child: journalWidget),
                    SizedBox(width: gap),
                    Expanded(
                      flex: 11,
                      child: InlineJournalComposer(
                        currentArea: area,
                        accent: accent,
                        onSave: (entry) => _addJournalEntry(context, entry),
                      ),
                    ),
                  ],
                );
              default:
                // Clean 2-column You preferences spread — no awkward map beside settings
                body = settingsWidget;
            }
          }

          return Directionality(
            textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              body: SafeArea(bottom: false, child: body),
              bottomNavigationBar: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(top: BorderSide(color: p.line, width: 0.7)),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: NavigationBar(
                        height: 62,
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        indicatorColor: accent.withValues(alpha: 0.16),
                        selectedIndex: _tabIndex,
                        onDestinationSelected: (i) => setState(() => _tabIndex = i),
                        destinations: [
                          NavigationDestination(icon: const Icon(Icons.wb_sunny_outlined), selectedIcon: const Icon(Icons.wb_sunny), label: strings.nowTab),
                          NavigationDestination(icon: const Icon(Icons.explore_outlined), selectedIcon: const Icon(Icons.explore), label: strings.exploreTab),
                          NavigationDestination(icon: const Icon(Icons.map_outlined), selectedIcon: const Icon(Icons.map), label: strings.mapTab),
                          NavigationDestination(icon: const Icon(Icons.book_outlined), selectedIcon: const Icon(Icons.book), label: strings.journalTab),
                          NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: strings.youTab),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
