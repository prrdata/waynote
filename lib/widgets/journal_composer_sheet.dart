import 'package:material_ui/material_ui.dart';
import '../core/theme/waynote_tokens.dart';
import '../data/models/journal_entry.dart';
import '../engine/contextual_guide.dart';

Future<void> showJournalComposerSheet(
  BuildContext context, {
  required String areaId,
  required String areaName,
  required Color accent,
  required ValueChanged<JournalEntry> onSave,
  String? placeId,
  String? placeName,
}) {
  final p = WaynotePalette.of(context);
  final noteCtrl = TextEditingController();
  var selectedMood = JournalMood.calm;
  final lightTag = ContextualGuide.lightTagForHour(DateTime.now().hour);

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('QUIET NOTE · $lightTag'.toUpperCase(),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent)),
                        const SizedBox(height: 2),
                        Text(placeName ?? areaName,
                            style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 12),
              Text('How does it feel right now?', style: TextStyle(fontSize: 13, color: p.inkSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: JournalMood.values.map((m) {
                  final active = m == selectedMood;
                  return ChoiceChip(
                    label: Text(m.label),
                    selected: active,
                    selectedColor: accent.withValues(alpha: 0.2),
                    onSelected: (_) => setState(() => selectedMood = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                autofocus: false,
                decoration: InputDecoration(
                  hintText: 'What made you pause here? (Private — stays on this phone)',
                  filled: true,
                  fillColor: p.surfaceMuted,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    final text = noteCtrl.text.trim();
                    onSave(
                      JournalEntry(
                        id: 'j-${DateTime.now().microsecondsSinceEpoch}',
                        areaId: areaId,
                        areaName: areaName,
                        placeId: placeId,
                        placeName: placeName,
                        mood: selectedMood,
                        note: text.isEmpty ? 'Paused for a quiet moment at ${placeName ?? areaName}.' : text,
                        lightTag: lightTag,
                        createdAt: DateTime.now().toUtc(),
                      ),
                    );
                    Navigator.pop(ctx);
                  },
                  child: const Text('Save privately on device'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
