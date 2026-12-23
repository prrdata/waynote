import 'package:material_ui/material_ui.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/place.dart';
import '../../data/remote/live_photo_service.dart';
import '../../widgets/live_place_photo.dart';

/// Unified Explore + Saved screen with real-time Wikimedia photo cards.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    required this.places,
    required this.savedIds,
    required this.accent,
    required this.halalOnly,
    required this.vegOnly,
    required this.strings,
    required this.onToggleSave,
    required this.onOpenPlace,
    this.selectedPlaceId,
  });

  final List<PlaceModel> places;
  final Set<String> savedIds;
  final Color accent;
  final bool halalOnly;
  final bool vegOnly;
  final WaynoteStrings strings;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<PlaceModel> onOpenPlace;
  final String? selectedPlaceId;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  PlaceCategory? _selected;
  bool _savedOnly = false;

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final filtered = widget.places.where((pl) {
      if (_savedOnly && !widget.savedIds.contains(pl.id)) return false;
      if (_selected != null && pl.category != _selected) return false;
      if (widget.halalOnly && !pl.isHalal) return false;
      if (widget.vegOnly && !pl.isVegetarian) return false;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(widget.strings.exploreTab,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: 12),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: !_savedOnly && _selected == null,
                selectedColor: widget.accent.withValues(alpha: 0.18),
                onSelected: (_) => setState(() {
                  _savedOnly = false;
                  _selected = null;
                }),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('${widget.strings.savedTab} (${widget.savedIds.length})'),
                selected: _savedOnly,
                selectedColor: widget.accent.withValues(alpha: 0.18),
                onSelected: (v) => setState(() => _savedOnly = v),
              ),
              const SizedBox(width: 8),
              for (final cat in PlaceCategory.values) ...[
                ChoiceChip(
                  label: Text(cat.label),
                  selected: _selected == cat && !_savedOnly,
                  selectedColor: widget.accent.withValues(alpha: 0.18),
                  onSelected: (_) => setState(() {
                    _savedOnly = false;
                    _selected = cat;
                  }),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: p.line)),
            child: Text(
              _savedOnly ? 'Tap the heart on any place to keep it here.' : 'No places match this filter yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.inkSecondary),
            ),
          )
        else
          for (final pl in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TactilePressable(
                onTap: () => widget.onOpenPlace(pl),
                child: Container(
                  decoration: BoxDecoration(
                    color: widget.selectedPlaceId == pl.id ? widget.accent.withValues(alpha: 0.08) : p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: widget.selectedPlaceId == pl.id ? widget.accent : p.line,
                      width: widget.selectedPlaceId == pl.id ? 1.5 : 1.0,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 96,
                        height: 100,
                        child: LivePlacePhoto(
                          photoUrl: pl.photoUrl ?? LivePhotoService.instance.urlForPlace(pl.id),
                          fallbackLandmarkKey: pl.category == PlaceCategory.mall ? 'reem' : 'louvre',
                          accent: widget.accent,
                          height: 100,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    widget.strings.isArabic ? pl.nameAr : pl.nameEn,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                  ),
                                  if (pl.isSponsored)
                                    Text(widget.strings.sponsored,
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: p.warn)),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                pl.summaryEn,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: p.inkSecondary),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                pl.formattedDistance != null
                                    ? '${pl.category.label} · ${pl.formattedDistance}'
                                    : pl.areHoursStale(DateTime.now().toUtc())
                                        ? widget.strings.checkBeforeYouGo
                                        : pl.category.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: pl.formattedDistance == null && pl.areHoursStale(DateTime.now().toUtc()) ? p.bad : widget.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          widget.savedIds.contains(pl.id) ? Icons.favorite : Icons.favorite_border,
                          color: widget.savedIds.contains(pl.id) ? widget.accent : p.inkTertiary,
                        ),
                        onPressed: () => widget.onToggleSave(pl.id),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
