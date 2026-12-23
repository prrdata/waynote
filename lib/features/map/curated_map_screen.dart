import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/area.dart';
import '../../data/models/journal_entry.dart';
import '../../data/models/place.dart';
import '../../data/remote/live_photo_service.dart';
import '../../widgets/journal_composer_sheet.dart';
import '../../widgets/live_place_photo.dart';

/// Calm interactive curated map using watermark-free, zero-API-key Esri basemaps:
/// - Light: Esri World Street Map (soft coastal blue + sandstone roads + bilingual labels)
/// - Dark: Esri Dark Gray Base + Dark Gray Reference labels
///
/// Features smart bounds fitting so nearby pins never stack in a pile, toggleable radial
/// arrival buffers (OFF by default for visual serenity), dynamic live/offline filter pills,
/// readable pin labels, and a floating preview card with Details, Jot note, and Open in Maps.
class CuratedMapScreen extends StatefulWidget {
  const CuratedMapScreen({
    super.key,
    required this.areas,
    required this.places,
    required this.accent,
    required this.strings,
    required this.onOpenPlace,
    this.focusPlace,
    this.focusArea,
    this.onFocusHandled,
    this.onAddJournalEntry,
    this.compact = false,
  });

  final List<AreaModel> areas;
  final List<PlaceModel> places;
  final Color accent;
  final WaynoteStrings strings;
  final ValueChanged<PlaceModel> onOpenPlace;
  final PlaceModel? focusPlace;
  final AreaModel? focusArea;
  final VoidCallback? onFocusHandled;
  final ValueChanged<JournalEntry>? onAddJournalEntry;
  final bool compact;

  @override
  State<CuratedMapScreen> createState() => _CuratedMapScreenState();
}

class _CuratedMapScreenState extends State<CuratedMapScreen> {
  final MapController _mapController = MapController();
  bool _showBuffers = false;
  PlaceModel? _selectedPlace;
  String _focusChip = 'all';
  PlaceCategory? _liveCategoryFilter;
  bool _mapReady = false;

  static const _auhCenter = LatLng(24.5020, 54.3880);
  static const _dxbCenter = LatLng(25.1965, 55.2744);

  bool get _isLiveMode => widget.places.any((p) => p.isLiveDiscovered);

  AreaModel? get _primaryLiveArea =>
      widget.areas.where((a) => a.isLiveDiscovered).firstOrNull;

  List<PlaceModel> get _visiblePlaces {
    if (_isLiveMode && _liveCategoryFilter != null) {
      return widget.places.where((p) => p.category == _liveCategoryFilter).toList();
    }
    return widget.places;
  }

  @override
  void initState() {
    super.initState();
    _selectedPlace = widget.focusPlace;
    if (widget.focusArea != null) {
      _focusChip = widget.focusArea!.id;
    } else if (_isLiveMode) {
      _focusChip = 'all';
    } else {
      _focusChip = 'auh';
    }
  }

  @override
  void didUpdateWidget(covariant CuratedMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final placesChanged = _placesSignature(widget.places) != _placesSignature(oldWidget.places);

    if (widget.focusPlace != null && widget.focusPlace?.id != oldWidget.focusPlace?.id) {
      setState(() => _selectedPlace = widget.focusPlace);
      if (_mapReady) {
        _mapController.move(LatLng(widget.focusPlace!.lat, widget.focusPlace!.lng), 15.0);
      }
      widget.onFocusHandled?.call();
    } else if (widget.focusArea != null && widget.focusArea?.id != oldWidget.focusArea?.id) {
      _jumpToArea(widget.focusArea!);
      widget.onFocusHandled?.call();
    } else if (placesChanged && _mapReady && widget.focusPlace == null) {
      setState(() {
        _selectedPlace = null;
        _liveCategoryFilter = null;
        _focusChip = _isLiveMode ? 'all' : 'auh';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitVisibleBounds());
    }
  }

  String _placesSignature(List<PlaceModel> list) {
    if (list.isEmpty) return '';
    return '${list.length}:${list.first.id}:${list.last.id}';
  }

  LatLng _initialCenter() {
    if (widget.focusPlace != null) return LatLng(widget.focusPlace!.lat, widget.focusPlace!.lng);
    if (widget.focusArea != null) return LatLng(widget.focusArea!.anchor.lat, widget.focusArea!.anchor.lng);
    final pts = _visiblePlaces;
    if (_isLiveMode && pts.isNotEmpty) {
      final lat = pts.map((p) => p.lat).reduce((a, b) => a + b) / pts.length;
      final lng = pts.map((p) => p.lng).reduce((a, b) => a + b) / pts.length;
      return LatLng(lat, lng);
    }
    if (_primaryLiveArea != null) {
      return LatLng(_primaryLiveArea!.anchor.lat, _primaryLiveArea!.anchor.lng);
    }
    return _auhCenter;
  }

  double _initialZoom() {
    if (widget.focusPlace != null) return 15.0;
    if (_isLiveMode) return 14.5;
    if (widget.focusArea?.level == AreaLevel.district) return 13.4;
    return 12.2;
  }

  void _fitVisibleBounds() {
    if (!_mapReady) return;
    List<PlaceModel> targetPlaces = _visiblePlaces;
    if (!_isLiveMode) {
      if (_focusChip == 'auh') {
        final auh = targetPlaces.where((p) => !p.areaId.contains('dxb')).toList();
        if (auh.isNotEmpty) targetPlaces = auh;
      } else if (_focusChip == 'dxb') {
        final dxb = targetPlaces.where((p) => p.areaId.contains('dxb')).toList();
        if (dxb.isNotEmpty) targetPlaces = dxb;
      } else {
        final byArea = targetPlaces.where((p) => p.areaId == _focusChip).toList();
        if (byArea.isNotEmpty) targetPlaces = byArea;
      }
    }
    final pts = targetPlaces.map((p) => LatLng(p.lat, p.lng)).toList();
    if (_primaryLiveArea != null && _isLiveMode) {
      pts.add(LatLng(_primaryLiveArea!.anchor.lat, _primaryLiveArea!.anchor.lng));
    }
    if (pts.isEmpty) {
      _mapController.move(_initialCenter(), _initialZoom());
      return;
    }
    if (pts.length == 1) {
      _mapController.move(pts.first, 15.0);
      return;
    }
    final bounds = LatLngBounds.fromPoints(pts);
    // Avoid zero-area bounds when coordinates coincide.
    final latSpan = (bounds.north - bounds.south).abs();
    final lngSpan = (bounds.east - bounds.west).abs();
    if (latSpan < 0.0008 && lngSpan < 0.0008) {
      _mapController.move(pts.first, 15.2);
      return;
    }
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: EdgeInsets.fromLTRB(
          52,
          widget.compact ? 96 : 114,
          52,
          _selectedPlace != null ? 196 : 92,
        ),
        maxZoom: _isLiveMode ? 15.3 : 13.8,
        minZoom: 6.5,
      ),
    );
  }

  void _jumpToPreset(String id) {
    setState(() {
      _focusChip = id;
      _selectedPlace = null;
      _liveCategoryFilter = null;
    });
    if (!_mapReady) return;
    if (id == 'all') {
      _fitVisibleBounds();
      return;
    }
    if (id == 'auh') {
      final auhPlaces = widget.places.where((p) => !p.areaId.contains('dxb')).toList();
      if (auhPlaces.length >= 2) {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(auhPlaces.map((p) => LatLng(p.lat, p.lng)).toList()),
            padding: EdgeInsets.fromLTRB(52, 114, 52, 92),
            maxZoom: 14.0,
          ),
        );
      } else {
        _mapController.move(_auhCenter, 12.2);
      }
      return;
    }
    if (id == 'dxb') {
      _mapController.move(_dxbCenter, 14.0);
      return;
    }
    final target = widget.areas.where((a) => a.id == id).firstOrNull;
    if (target != null) {
      _jumpToArea(target);
    }
  }

  void _jumpToArea(AreaModel area) {
    setState(() {
      _focusChip = area.id;
      _selectedPlace = null;
    });
    if (!_mapReady) return;
    final areaPlaces = widget.places.where((p) => p.areaId == area.id).toList();
    if (areaPlaces.length >= 2) {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(areaPlaces.map((p) => LatLng(p.lat, p.lng)).toList()),
          padding: const EdgeInsets.fromLTRB(52, 114, 52, 92),
          maxZoom: 15.2,
        ),
      );
      return;
    }
    final zoom = area.level == AreaLevel.country
        ? 7.2
        : area.level == AreaLevel.city
            ? 11.8
            : 13.8;
    _mapController.move(LatLng(area.anchor.lat, area.anchor.lng), zoom);
  }

  Future<void> _openInMaps(PlaceModel place) async {
    final appleUri = Uri.parse(
      'https://maps.apple.com/?ll=${place.lat},${place.lng}&q=${Uri.encodeComponent(place.nameEn)}',
    );
    final googleUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${place.lat},${place.lng}',
    );
    final isIos = Theme.of(context).platform == TargetPlatform.iOS;
    final primary = isIos ? appleUri : googleUri;
    if (await canLaunchUrl(primary)) {
      await launchUrl(primary, mode: LaunchMode.externalApplication);
    } else if (await canLaunchUrl(googleUri)) {
      await launchUrl(googleUri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open Maps for ${place.nameEn}.')),
      );
    }
  }

  IconData _iconFor(PlaceCategory cat) {
    switch (cat) {
      case PlaceCategory.history:
        return Icons.account_balance;
      case PlaceCategory.scenery:
        return Icons.park;
      case PlaceCategory.mall:
        return Icons.shopping_bag;
      case PlaceCategory.food:
        return Icons.restaurant;
      case PlaceCategory.experience:
        return Icons.auto_awesome;
    }
  }

  Color _pinColor(PlaceCategory cat, Color cityAccent) {
    switch (cat) {
      case PlaceCategory.history:
        return cityAccent;
      case PlaceCategory.scenery:
        return const Color(0xFF2D7D5F);
      case PlaceCategory.mall:
        return const Color(0xFF4F5D95);
      case PlaceCategory.food:
        return const Color(0xFFB85A2A);
      case PlaceCategory.experience:
        return const Color(0xFF1F7A7A);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visiblePlaces = _visiblePlaces;
    final districts = widget.areas
        .where((a) => a.level == AreaLevel.district && (!_isLiveMode || a.isLiveDiscovered))
        .toList();

    final availableCats = <PlaceCategory>[
      for (final c in PlaceCategory.values)
        if (widget.places.any((pl) => pl.category == c)) c,
    ];

    final offlinePresets = <(String, String)>[
      ('auh', 'All Abu Dhabi'),
      ('ae-auh-corniche', 'Corniche'),
      ('ae-auh-reem', 'Al Reem'),
      ('ae-auh-saadiyat', 'Saadiyat'),
      ('dxb', 'Downtown Dubai'),
    ];

    final mapBg = isDark ? const Color(0xFF202226) : const Color(0xFFE7EFF4);

    return ClipRRect(
      borderRadius: widget.compact ? BorderRadius.circular(24) : BorderRadius.zero,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              backgroundColor: mapBg,
              initialCenter: _initialCenter(),
              initialZoom: _initialZoom(),
              minZoom: 5.5,
              maxZoom: 18.0,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () {
                _mapReady = true;
                if (widget.focusPlace != null) {
                  _mapController.move(LatLng(widget.focusPlace!.lat, widget.focusPlace!.lng), 15.0);
                  widget.onFocusHandled?.call();
                } else if (widget.focusArea != null) {
                  _jumpToArea(widget.focusArea!);
                  widget.onFocusHandled?.call();
                } else {
                  _fitVisibleBounds();
                }
              },
              onTap: (_, __) {
                if (_selectedPlace != null) {
                  setState(() => _selectedPlace = null);
                }
              },
            ),
            children: [
              // Watermark-free, zero-API-key Esri basemap tiles
              TileLayer(
                urlTemplate: isDark
                    ? 'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}'
                    : 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
                maxNativeZoom: isDark ? 16 : 17,
                maxZoom: 18,
                userAgentPackageName: 'com.waynote.waynote',
                errorTileCallback: (_, __, ___) {
                  // Offline-friendly silent fallback: pins and area aura remain usable.
                },
              ),
              if (isDark)
                TileLayer(
                  urlTemplate:
                      'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
                  maxNativeZoom: 16,
                  maxZoom: 18,
                  userAgentPackageName: 'com.waynote.waynote',
                  errorTileCallback: (_, __, ___) {},
                ),

              // Soft radial arrival buffers (only visible when explicitly toggled ON)
              if (_showBuffers)
                CircleLayer(
                  circles: [
                    for (final d in districts)
                      CircleMarker(
                        point: LatLng(d.anchor.lat, d.anchor.lng),
                        radius: (d.entryRadiusM + d.exitBufferM).toDouble(),
                        useRadiusInMeter: true,
                        color: widget.accent.withValues(alpha: isDark ? 0.10 : 0.08),
                        borderColor: widget.accent.withValues(alpha: 0.55),
                        borderStrokeWidth: 1.2,
                      ),
                  ],
                ),

              // Subtle "you are near" anchor dot in live mode
              if (_isLiveMode && _primaryLiveArea != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(_primaryLiveArea!.anchor.lat, _primaryLiveArea!.anchor.lng),
                      width: 24,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          color: widget.accent.withValues(alpha: 0.24),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: widget.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              // Curated place pins with optional clean name pill
              MarkerLayer(
                markers: [
                  for (final pl in visiblePlaces)
                    _buildPlaceMarker(
                      pl,
                      selected: _selectedPlace?.id == pl.id,
                      showLabel: _selectedPlace?.id == pl.id || visiblePlaces.length <= 6,
                      palette: p,
                      isDark: isDark,
                    ),
                ],
              ),
            ],
          ),

          // Top Floating Dynamic Pills + Subtle Status
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(right: 12),
                  child: Row(
                    children: _isLiveMode
                        ? [
                            _MapPill(
                              label: 'Near ${_primaryLiveArea?.nameEn ?? 'you'}',
                              active: _liveCategoryFilter == null,
                              accent: widget.accent,
                              palette: p,
                              onTap: () {
                                setState(() {
                                  _liveCategoryFilter = null;
                                  _selectedPlace = null;
                                });
                                _fitVisibleBounds();
                              },
                            ),
                            const SizedBox(width: 6),
                            for (final cat in availableCats) ...[
                              _MapPill(
                                label: cat.label,
                                active: _liveCategoryFilter == cat,
                                accent: widget.accent,
                                palette: p,
                                onTap: () {
                                  setState(() {
                                    _liveCategoryFilter = _liveCategoryFilter == cat ? null : cat;
                                    _selectedPlace = null;
                                  });
                                  WidgetsBinding.instance.addPostFrameCallback((_) => _fitVisibleBounds());
                                },
                              ),
                              const SizedBox(width: 6),
                            ],
                          ]
                        : [
                            for (final item in offlinePresets) ...[
                              _MapPill(
                                label: item.$2,
                                active: _focusChip == item.$1,
                                accent: widget.accent,
                                palette: p,
                                onTap: () => _jumpToPreset(item.$1),
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: p.surface.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: p.line),
                      ),
                      child: Text(
                        '${visiblePlaces.length} place${visiblePlaces.length == 1 ? '' : 's'} · Quiet arrival',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p.ok),
                      ),
                    ),
                    TactilePressable(
                      onTap: () => setState(() => _showBuffers = !_showBuffers),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _showBuffers ? widget.accent.withValues(alpha: 0.92) : p.surface.withValues(alpha: 0.90),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: _showBuffers ? widget.accent : p.line),
                        ),
                        child: Text(
                          _showBuffers ? 'Arrival ring ON' : 'Arrival ring',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _showBuffers ? Colors.white : p.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Floating Zoom + Fit Controls
          Positioned(
            right: 12,
            bottom: _selectedPlace != null ? 188 : 42,
            child: Column(
              children: [
                _MapIconBtn(
                  icon: Icons.add,
                  palette: p,
                  onTap: () {
                    if (_mapReady) {
                      _mapController.move(_mapController.camera.center, (_mapController.camera.zoom + 1).clamp(5.5, 18.0));
                    }
                  },
                ),
                const SizedBox(height: 6),
                _MapIconBtn(
                  icon: Icons.remove,
                  palette: p,
                  onTap: () {
                    if (_mapReady) {
                      _mapController.move(_mapController.camera.center, (_mapController.camera.zoom - 1).clamp(5.5, 18.0));
                    }
                  },
                ),
                const SizedBox(height: 6),
                _MapIconBtn(
                  icon: Icons.filter_center_focus,
                  palette: p,
                  onTap: _fitVisibleBounds,
                ),
              ],
            ),
          ),

          // Selected Place Preview Card
          if (_selectedPlace != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 32,
              child: _SelectedPlaceCard(
                place: _selectedPlace!,
                palette: p,
                accent: widget.accent,
                strings: widget.strings,
                onClose: () => setState(() => _selectedPlace = null),
                onDetails: () => widget.onOpenPlace(_selectedPlace!),
                onOpenInMaps: () => _openInMaps(_selectedPlace!),
                onJotNote: widget.onAddJournalEntry == null
                    ? null
                    : () => showJournalComposerSheet(
                          context,
                          areaId: _selectedPlace!.areaId,
                          areaName: _selectedPlace!.nameEn,
                          placeId: _selectedPlace!.id,
                          placeName: _selectedPlace!.nameEn,
                          accent: widget.accent,
                          onSave: widget.onAddJournalEntry!,
                        ),
              ),
            ),

          // Clean Esri + OpenStreetMap Attribution
          Positioned(
            bottom: 6,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.84),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Tiles © Esri · © OpenStreetMap contributors',
                style: TextStyle(fontSize: 10, color: p.inkTertiary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Marker _buildPlaceMarker(
    PlaceModel pl, {
    required bool selected,
    required bool showLabel,
    required WaynotePalette palette,
    required bool isDark,
  }) {
    final pinSize = selected ? 44.0 : 34.0;
    final label = widget.strings.isArabic ? pl.nameAr : pl.nameEn;

    return Marker(
      point: LatLng(pl.lat, pl.lng),
      width: showLabel ? 128 : pinSize + 6,
      height: showLabel ? pinSize + 30 : pinSize + 6,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => _selectedPlace = pl);
          if (_mapReady) {
            _mapController.move(
              LatLng(pl.lat, pl.lng),
              _mapController.camera.zoom.clamp(14.0, 16.2),
            );
          }
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: selected ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              child: Container(
                width: pinSize,
                height: pinSize,
                decoration: BoxDecoration(
                  color: _pinColor(pl.category, widget.accent),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: selected ? 3.0 : 2.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: selected ? 0.34 : 0.24),
                      blurRadius: selected ? 12 : 7,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(_iconFor(pl.category), color: Colors.white, size: selected ? 20 : 16),
              ),
            ),
            if (showLabel) ...[
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? widget.accent
                      : palette.surface.withValues(alpha: isDark ? 0.90 : 0.94),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : palette.ink,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MapPill extends StatelessWidget {
  const _MapPill({
    required this.label,
    required this.active,
    required this.accent,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color accent;
  final WaynotePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? accent : palette.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? accent : palette.line),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : palette.ink,
          ),
        ),
      ),
    );
  }
}

class _MapIconBtn extends StatelessWidget {
  const _MapIconBtn({required this.icon, required this.palette, required this.onTap});
  final IconData icon;
  final WaynotePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: palette.surface.withValues(alpha: 0.94),
          shape: BoxShape.circle,
          border: Border.all(color: palette.line),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Icon(icon, size: 20, color: palette.ink),
      ),
    );
  }
}

class _SelectedPlaceCard extends StatelessWidget {
  const _SelectedPlaceCard({
    required this.place,
    required this.palette,
    required this.accent,
    required this.strings,
    required this.onClose,
    required this.onDetails,
    required this.onOpenInMaps,
    this.onJotNote,
  });

  final PlaceModel place;
  final WaynotePalette palette;
  final Color accent;
  final WaynoteStrings strings;
  final VoidCallback onClose;
  final VoidCallback onDetails;
  final VoidCallback onOpenInMaps;
  final VoidCallback? onJotNote;

  @override
  Widget build(BuildContext context) {
    final stale = place.areHoursStale(DateTime.now().toUtc());
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.line),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 60,
                height: 60,
                child: LivePlacePhoto(
                  photoUrl: place.photoUrl ?? LivePhotoService.instance.urlForPlace(place.id),
                  fallbackLandmarkKey: place.category == PlaceCategory.mall ? 'reem' : 'louvre',
                  accent: accent,
                  height: 60,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.isArabic ? place.nameAr : place.nameEn,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Wrap(
                      spacing: 5,
                      children: [
                        Text(
                          place.formattedDistance != null
                              ? '${place.category.label} · ${place.formattedDistance}'
                              : place.category.label,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: accent),
                        ),
                        if (stale && !(place.isLiveDiscovered && place.hoursText == null))
                          Text('· Check hours', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: palette.bad)),
                      ],
                    ),
                    Text(place.summaryEn, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: palette.inkSecondary)),
                  ],
                ),
              ),
              IconButton(visualDensity: VisualDensity.compact, onPressed: onClose, icon: const Icon(Icons.close, size: 18)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent, padding: const EdgeInsets.symmetric(vertical: 9)),
                  onPressed: onDetails,
                  child: const Text('Details', style: TextStyle(fontSize: 12.5)),
                ),
              ),
              const SizedBox(width: 6),
              if (onJotNote != null) ...[
                OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9)),
                  onPressed: onJotNote,
                  child: const Icon(Icons.edit_note, size: 18),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 9)),
                  onPressed: onOpenInMaps,
                  icon: const Icon(Icons.open_in_new, size: 15),
                  label: Text(strings.openInMaps, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
