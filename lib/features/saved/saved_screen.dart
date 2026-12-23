import 'package:material_ui/material_ui.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/place.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({
    super.key,
    required this.places,
    required this.savedIds,
    required this.accent,
    required this.strings,
    required this.onToggleSave,
    required this.onOpenPlace,
  });

  final List<PlaceModel> places;
  final Set<String> savedIds;
  final Color accent;
  final WaynoteStrings strings;
  final ValueChanged<String> onToggleSave;
  final ValueChanged<PlaceModel> onOpenPlace;

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final saved = places.where((pl) => savedIds.contains(pl.id)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(strings.savedTab, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Stored offline on device · ${saved.length} saved', style: TextStyle(color: p.inkSecondary, fontSize: 13)),
        const SizedBox(height: 12),
        if (saved.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: p.line)),
            child: const Text('Tap the heart on any place to keep it ready offline.', textAlign: TextAlign.center),
          )
        else
          for (final pl in saved)
            Card(
              color: p.surface,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.line)),
              child: ListTile(
                title: Text(strings.isArabic ? pl.nameAr : pl.nameEn, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(pl.summaryEn, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  icon: Icon(Icons.favorite, color: accent),
                  onPressed: () => onToggleSave(pl.id),
                ),
                onTap: () => onOpenPlace(pl),
              ),
            ),
      ],
    );
  }
}
