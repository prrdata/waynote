import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/journal_entry.dart';
import '../../data/models/place.dart';
import '../../data/remote/live_photo_service.dart';
import '../../engine/contextual_guide.dart';
import '../../widgets/journal_composer_sheet.dart';
import '../../widgets/live_place_photo.dart';
import '../../widgets/provenance_sheet.dart';
import '../../widgets/report_mistake_sheet.dart';

/// Reusable place detail body used both inside modal bottom sheets (phones)
/// and inline in the Explore master-detail pane (unfolded iPhone Duo).
class PlaceDetailContent extends StatelessWidget {
  const PlaceDetailContent({
    super.key,
    required this.place,
    required this.accent,
    required this.saved,
    required this.strings,
    required this.onToggleSave,
    required this.onSubmitMistake,
    this.onViewOnMap,
    this.onAddJournalEntry,
    this.isModal = false,
  });

  final PlaceModel place;
  final Color accent;
  final bool saved;
  final WaynoteStrings strings;
  final VoidCallback onToggleSave;
  final VoidCallback? onViewOnMap;
  final ValueChanged<JournalEntry>? onAddJournalEntry;
  final void Function(String category, String note) onSubmitMistake;
  final bool isModal;

  Future<void> _openInMaps(BuildContext context) async {
    final isIos = Theme.of(context).platform == TargetPlatform.iOS;
    final appleUri = Uri.parse(
      'https://maps.apple.com/?ll=${place.lat},${place.lng}&q=${Uri.encodeComponent(place.nameEn)}',
    );
    final googleUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${place.lat},${place.lng}',
    );
    final primary = isIos ? appleUri : googleUri;

    final opened = await launchUrl(primary, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open Maps for ${place.nameEn}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final now = DateTime.now().toUtc();
    final visibleHours = place.visibleHours(now);
    final tip = ContextualGuide.tipFor(areaId: place.areaId, hour: DateTime.now().hour);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        LivePlacePhoto(
          photoUrl: place.photoUrl ?? LivePhotoService.instance.urlForPlace(place.id),
          fallbackLandmarkKey: place.category == PlaceCategory.mall ? 'reem' : 'louvre',
          accent: accent,
          height: isModal ? 184 : 220,
          showCredit: true,
          borderRadius: BorderRadius.circular(22),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.isArabic ? place.nameAr : place.nameEn,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${place.category.label}${place.formattedDistance != null ? " · ${place.formattedDistance}" : ""}${place.isHalal ? " · Halal" : ""}${place.isVegetarian ? " · Veg" : ""}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: accent),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(saved ? Icons.favorite : Icons.favorite_border, color: saved ? accent : p.inkTertiary),
              onPressed: onToggleSave,
            ),
          ],
        ),
        if (place.isSponsored)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(place.sponsorLabel ?? strings.sponsored,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.warn)),
          ),
        const SizedBox(height: 8),
        Text(place.summaryEn, style: TextStyle(fontSize: 14, height: 1.5, color: p.inkSecondary)),
        const SizedBox(height: 12),

        // Calm hours & best rhythm card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: p.surfaceMuted, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                visibleHours == null ? strings.checkBeforeYouGo : 'Opening hours',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: visibleHours == null ? p.bad : p.ok),
              ),
              const SizedBox(height: 3),
              Text(
                visibleHours ?? 'Hours are older than 7 days and intentionally hidden.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text('Right now · ${tip.windowLabel} · ${tip.paceLabel}',
                  style: TextStyle(fontSize: 12, color: p.inkTertiary)),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Primary actions
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: accent, padding: const EdgeInsets.symmetric(vertical: 13)),
                onPressed: () => _openInMaps(context),
                icon: const Icon(Icons.open_in_new, size: 17),
                label: Text(strings.openInMaps),
              ),
            ),
            if (onViewOnMap != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 13)),
                  onPressed: () {
                    if (isModal) Navigator.pop(context);
                    onViewOnMap!();
                  },
                  icon: Icon(Icons.map_outlined, size: 17, color: accent),
                  label: const Text('Show on Map'),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (onAddJournalEntry != null)
              OutlinedButton.icon(
                onPressed: () => showJournalComposerSheet(
                  context,
                  areaId: place.areaId,
                  areaName: place.nameEn,
                  placeId: place.id,
                  placeName: place.nameEn,
                  accent: accent,
                  onSave: (entry) {
                    onAddJournalEntry!(entry);
                    if (isModal) Navigator.pop(context);
                  },
                ),
                icon: const Icon(Icons.edit_note, size: 18),
                label: const Text('Jot note here'),
              ),
            OutlinedButton.icon(
              onPressed: () => showProvenanceSheet(
                context,
                title: place.nameEn,
                sources: place.sources,
                note: place.factEn,
              ),
              icon: const Icon(Icons.verified_outlined, size: 16),
              label: Text('${place.sources.length} source${place.sources.length == 1 ? '' : 's'}'),
            ),
            TextButton(
              onPressed: () => showReportMistakeSheet(
                context,
                subjectName: place.nameEn,
                accent: accent,
                onSubmit: onSubmitMistake,
              ),
              child: Text(strings.reportMistake),
            ),
          ],
        ),
      ],
    );
  }
}

class PlaceDetailSheet extends StatelessWidget {
  const PlaceDetailSheet({
    super.key,
    required this.place,
    required this.accent,
    required this.saved,
    required this.strings,
    required this.onToggleSave,
    required this.onSubmitMistake,
    this.onViewOnMap,
    this.onAddJournalEntry,
  });

  final PlaceModel place;
  final Color accent;
  final bool saved;
  final WaynoteStrings strings;
  final VoidCallback onToggleSave;
  final VoidCallback? onViewOnMap;
  final ValueChanged<JournalEntry>? onAddJournalEntry;
  final void Function(String category, String note) onSubmitMistake;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
          child: PlaceDetailContent(
            place: place,
            accent: accent,
            saved: saved,
            strings: strings,
            onToggleSave: onToggleSave,
            onViewOnMap: onViewOnMap,
            onAddJournalEntry: onAddJournalEntry,
            onSubmitMistake: onSubmitMistake,
            isModal: true,
          ),
        ),
      ),
    );
  }
}
