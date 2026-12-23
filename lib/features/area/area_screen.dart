import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/area.dart';
import '../../data/models/journal_entry.dart';
import '../../data/models/place.dart';
import '../../data/remote/live_photo_service.dart';
import '../../engine/contextual_guide.dart';
import '../../widgets/journal_composer_sheet.dart';
import '../../widgets/live_place_photo.dart';
import '../../widgets/provenance_sheet.dart';
import '../../widgets/report_mistake_sheet.dart';

/// Serene "Now" screen designed with Hick's Law & Progressive Disclosure:
/// - Calm real-time hero photograph + concise title & 2-sentence story
/// - One climate/time-aware quiet tip (instead of dashboard clutter)
/// - Tappable curated picks & quick "Save a quiet note" journal trigger
/// - Sources, customs & mistake reporting tucked neatly behind "Go deeper"
class AreaScreen extends StatelessWidget {
  const AreaScreen({
    super.key,
    required this.area,
    required this.nearbyPlaces,
    required this.allPlaces,
    required this.savedIds,
    required this.strings,
    required this.accent,
    required this.paused,
    required this.offline,
    required this.lastUpdatedLabel,
    required this.onTogglePause,
    required this.onToggleSave,
    required this.onOpenPlace,
    required this.onShowAreaOnMap,
    required this.onPickManualArea,
    required this.onAddJournalEntry,
    required this.onSubmitMistake,
    this.onLocateMe,
    this.isLocating = false,
    this.catchUpMessage,
    this.onDismissCatchUp,
    this.weakGpsAreaName,
    this.onConfirmWeakGps,
  });

  final AreaModel area;
  final List<PlaceModel> nearbyPlaces;
  final List<PlaceModel> allPlaces;
  final Set<String> savedIds;
  final WaynoteStrings strings;
  final Color accent;
  final bool paused;
  final bool offline;
  final String lastUpdatedLabel;
  final VoidCallback onTogglePause;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<PlaceModel> onOpenPlace;
  final ValueChanged<AreaModel> onShowAreaOnMap;
  final VoidCallback onPickManualArea;
  final ValueChanged<JournalEntry> onAddJournalEntry;
  final void Function(String subject, String category, String note) onSubmitMistake;
  final VoidCallback? onLocateMe;
  final bool isLocating;
  final String? catchUpMessage;
  final VoidCallback? onDismissCatchUp;
  final String? weakGpsAreaName;
  final VoidCallback? onConfirmWeakGps;

  /// Generic token-overlap match — zero hardcoded place or landmark names.
  PlaceModel? _matchSuggestion(String label) {
    final cleanLabel = label.toLowerCase().trim();
    if (cleanLabel.isEmpty) return null;
    for (final pl in allPlaces) {
      final name = pl.nameEn.toLowerCase().trim();
      if (name == cleanLabel || cleanLabel.contains(name) || name.contains(cleanLabel)) {
        return pl;
      }
    }
    final words = cleanLabel.split(RegExp(r'[\s,&·]+')).where((w) => w.length >= 4).toSet();
    PlaceModel? best;
    var bestScore = 0;
    for (final pl in allPlaces) {
      final pWords = pl.nameEn.toLowerCase().split(RegExp(r'[\s,&·]+')).where((w) => w.length >= 4).toSet();
      final overlap = words.intersection(pWords).length;
      if (overlap > bestScore) {
        bestScore = overlap;
        best = pl;
      }
    }
    return bestScore >= 2 ? best : null;
  }

  void _onTapSuggestion(BuildContext context, String label, bool isFood) {
    final match = _matchSuggestion(label);
    if (match != null) {
      onOpenPlace(match);
      return;
    }
    final p = WaynotePalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isFood ? 'LOCAL MUST TRY' : 'LOCAL HIGHLIGHT',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent)),
              const SizedBox(height: 4),
              Text(label, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                'A local favorite around ${area.nameEn}. Jump to the map or hand off directions to Maps.',
                style: TextStyle(color: p.inkSecondary, fontSize: 13.5),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: accent, padding: const EdgeInsets.symmetric(vertical: 12)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onShowAreaOnMap(area);
                      },
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('Show on Map'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                      onPressed: () async {
                        final q = Uri.encodeComponent('$label ${area.nameEn}');
                        final isIos = Theme.of(ctx).platform == TargetPlatform.iOS;
                        final uri = isIos
                            ? Uri.parse('https://maps.apple.com/?q=$q')
                            : Uri.parse('https://www.google.com/maps/search/?api=1&query=$q');
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      },
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: Text(strings.openInMaps),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final historyFact = area.primaryHistoryFact;
    final moment = ContextualGuide.tipFor(areaId: area.id, hour: DateTime.now().hour);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
      children: [
        // Quiet Top Bar (Switch area + Locate me + Pause)
        Row(
          children: [
            Expanded(
              child: TactilePressable(
                onTap: onPickManualArea,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        area.displayName(strings.isArabic),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Icon(Icons.keyboard_arrow_down, size: 18, color: accent),
                  ],
                ),
              ),
            ),
            if (onLocateMe != null) ...[
              TactilePressable(
                onTap: isLocating ? null : onLocateMe,
                semanticLabel: 'Discover nearest places from my location',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(WaynoteRadii.pill),
                    border: Border.all(color: p.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLocating)
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                        )
                      else
                        Icon(Icons.near_me_outlined, size: 14, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        isLocating ? 'Finding' : 'Near me',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: accent),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            TactilePressable(
              onTap: onTogglePause,
              semanticLabel: paused ? 'Resume arrival alerts' : 'Pause arrival alerts',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: paused ? p.warnBg : p.surface,
                  borderRadius: BorderRadius.circular(WaynoteRadii.pill),
                  border: Border.all(color: paused ? p.warn : p.line),
                ),
                child: Text(
                  paused ? 'Paused' : 'Quiet',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: paused ? p.warn : p.inkSecondary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Single Catch-Up Card (only shown when background transitions were missed while closed)
        if (catchUpMessage != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Catch-up summary', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accent)),
                      const SizedBox(height: 2),
                      Text(catchUpMessage!, style: TextStyle(fontSize: 13, color: p.ink)),
                    ],
                  ),
                ),
                TextButton(onPressed: onDismissCatchUp, child: const Text('Got it')),
              ],
            ),
          ),
        ],

        // Weak GPS confirmation (only shown when accuracy > 100 m — never guesses silently)
        if (weakGpsAreaName != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.warn),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('GPS is weak right now — checking first',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.warn)),
                const SizedBox(height: 4),
                Text('Are you in $weakGpsAreaName?',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: accent),
                        onPressed: onConfirmWeakGps,
                        child: const Text('Yes'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onPickManualArea,
                        child: Text(strings.manualArea),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        // Serene Photographic Hero Card
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(WaynoteRadii.hero),
            border: Border.all(color: p.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  LivePlacePhoto(
                    photoUrl: area.photoUrl ?? LivePhotoService.instance.urlForArea(area.id),
                    fallbackLandmarkKey: area.landmarkKey,
                    accent: accent,
                    height: 224,
                    showCredit: true,
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.08),
                              Colors.black.withValues(alpha: 0.62),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${area.level.name.toUpperCase()} · ${ContextualGuide.bestWindowForArea(area.id).toUpperCase()}',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.6,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          area.displayName(strings.isArabic),
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white, height: 1.08),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          area.displaySubtitle(strings.isArabic),
                          style: TextStyle(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.90)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 2-sentence story
                    Text(area.historyText, style: TextStyle(fontSize: 14.5, height: 1.52, color: p.ink)),
                    const SizedBox(height: 14),

                    // Single time-aware quiet rhythm note
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.wb_twilight_rounded, size: 18, color: accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${moment.windowLabel} · ${moment.paceLabel}',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent)),
                                const SizedBox(height: 2),
                                Text(moment.tip, style: TextStyle(fontSize: 13, height: 1.4, color: p.inkSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Primary Serene Actions (Journal + Map)
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: () => showJournalComposerSheet(
                              context,
                              areaId: area.id,
                              areaName: area.nameEn,
                              accent: accent,
                              onSave: onAddJournalEntry,
                            ),
                            icon: const Icon(Icons.edit_note, size: 19),
                            label: Text(strings.writeMoment, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)),
                          onPressed: () => onShowAreaOnMap(area),
                          icon: Icon(Icons.map_outlined, size: 18, color: accent),
                          label: const Text('Map'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Curated Tappable Picks (clean rows, no boxed clutter)
        Text(strings.mustSee, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final item in area.mustSee)
          _QuietPickRow(label: item, icon: Icons.place_outlined, accent: accent, onTap: () => _onTapSuggestion(context, item, false)),

        const SizedBox(height: 14),
        Text(strings.mustTry, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final item in area.mustTry)
          _QuietPickRow(label: item, icon: Icons.local_cafe_outlined, accent: accent, onTap: () => _onTapSuggestion(context, item, true)),

        // Nearby Live-Photo Highlights
        if (nearbyPlaces.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Nearby highlights', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          SizedBox(
            height: 204,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: nearbyPlaces.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (ctx, i) {
                final pl = nearbyPlaces[i];
                final stale = pl.areHoursStale(DateTime.now().toUtc());
                return TactilePressable(
                  onTap: () => onOpenPlace(pl),
                  child: Container(
                    width: 212,
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: p.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LivePlacePhoto(
                          photoUrl: pl.photoUrl ?? LivePhotoService.instance.urlForPlace(pl.id),
                          fallbackLandmarkKey: pl.category == PlaceCategory.mall ? 'reem' : 'louvre',
                          accent: accent,
                          height: 118,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.isArabic ? pl.nameAr : pl.nameEn,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                stale && pl.isLiveDiscovered && pl.hoursText == null
                                    ? '${pl.category.label}${pl.formattedDistance != null ? " · ${pl.formattedDistance}" : ""}'
                                    : stale
                                        ? strings.checkBeforeYouGo
                                        : '${pl.category.label}${pl.formattedDistance != null ? " · ${pl.formattedDistance}" : ""}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: stale && !(pl.isLiveDiscovered && pl.hoursText == null) ? p.bad : accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],

        // Progressive Disclosure: Depth & Verification tucked calmly below
        const SizedBox(height: 18),
        Material(
          color: p.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: p.line),
          ),
          child: ExpansionTile(
            title: Text(strings.goDeeper, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              if (area.customsEn != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Local customs: ${area.customsEn}', style: TextStyle(fontSize: 13, color: p.inkSecondary)),
                ),
                const SizedBox(height: 10),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Pack status: ${offline ? "Offline · " : ""}$lastUpdatedLabel',
                    style: TextStyle(fontSize: 12, color: p.inkTertiary)),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (historyFact != null)
                    OutlinedButton.icon(
                      onPressed: () => showProvenanceSheet(
                        context,
                        title: area.displayName(strings.isArabic),
                        sources: historyFact.sources,
                        note: 'Verified by ${historyFact.distinctSourceCount} independent sources. AI summarizes retrieved facts only.',
                      ),
                      icon: Icon(Icons.verified_outlined, size: 17, color: p.ok),
                      label: Text(historyFact.distinctSourceCount >= 2 ? strings.verifiedTwoSources : '1 live source'),
                    ),
                  TextButton(
                    onPressed: () => showReportMistakeSheet(
                      context,
                      subjectName: area.nameEn,
                      accent: accent,
                      onSubmit: (cat, note) => onSubmitMistake(area.id, cat, note),
                    ),
                    child: Text(strings.reportMistake),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuietPickRow extends StatelessWidget {
  const _QuietPickRow({
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    return TactilePressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
            ),
            Icon(Icons.chevron_right, size: 18, color: p.inkTertiary),
          ],
        ),
      ),
    );
  }
}
