import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/area.dart';
import '../../data/models/journal_entry.dart';
import '../../data/remote/live_photo_service.dart';
import '../../engine/contextual_guide.dart';
import '../../widgets/journal_composer_sheet.dart';
import '../../widgets/live_place_photo.dart';

/// Private on-device travel journal tied to areas and nearby places.
/// Rooted in Affect Labeling & Peak-End psychology: one mood, one light cue, one memory.
class JournalScreen extends StatefulWidget {
  const JournalScreen({
    super.key,
    required this.currentArea,
    required this.entries,
    required this.accent,
    required this.onAddEntry,
    required this.onDeleteEntry,
    this.hideComposerPrompt = false,
  });

  final AreaModel currentArea;
  final List<JournalEntry> entries;
  final Color accent;
  final ValueChanged<JournalEntry> onAddEntry;
  final ValueChanged<String> onDeleteEntry;
  final bool hideComposerPrompt;

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  JournalMood? _filterMood;

  String _formatDate(DateTime dt) {
    final l = dt.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    return '${l.day} ${months[l.month - 1]} · $hh:$mm';
  }

  void _exportText(BuildContext context) {
    final buffer = StringBuffer('Waynote Private Journal\n\n');
    for (final e in widget.entries) {
      buffer.writeln('${e.placeName ?? e.areaName} (${e.mood.label} · ${e.lightTag})');
      buffer.writeln(_formatDate(e.createdAt));
      buffer.writeln(e.note);
      buffer.writeln('---');
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Journal copied to clipboard — private & local.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final filtered = _filterMood == null
        ? widget.entries
        : widget.entries.where((e) => e.mood == _filterMood).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Journal', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  Text('Private notes on this phone · Never uploaded',
                      style: TextStyle(fontSize: 12, color: p.inkTertiary)),
                ],
              ),
            ),
            if (widget.entries.isNotEmpty)
              IconButton(
                tooltip: 'Copy journal text',
                onPressed: () => _exportText(context),
                icon: Icon(Icons.ios_share, size: 20, color: p.inkSecondary),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Nearby Reflection Prompt (hidden when unfolded Duo hosts the inline diary page)
        if (!widget.hideComposerPrompt) ...[
          TactilePressable(
            onTap: () => showJournalComposerSheet(
              context,
              areaId: widget.currentArea.id,
              areaName: widget.currentArea.nameEn,
              accent: widget.accent,
              onSave: widget.onAddEntry,
            ),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: widget.accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: widget.accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: widget.accent,
                    foregroundColor: Colors.white,
                    child: const Icon(Icons.edit_note, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Near ${widget.currentArea.nameEn}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        const SizedBox(height: 2),
                        Text('Capture one quiet feeling or observation from today.',
                            style: TextStyle(fontSize: 12.5, color: p.inkSecondary)),
                      ],
                    ),
                  ),
                  Icon(Icons.add_circle_outline, color: widget.accent),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Mood Filter Strip
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: Text('All (${widget.entries.length})'),
                selected: _filterMood == null,
                onSelected: (_) => setState(() => _filterMood = null),
              ),
              const SizedBox(width: 6),
              for (final m in JournalMood.values) ...[
                ChoiceChip(
                  label: Text(m.label),
                  selected: _filterMood == m,
                  selectedColor: widget.accent.withValues(alpha: 0.18),
                  onSelected: (_) => setState(() => _filterMood = m),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.line),
            ),
            child: Column(
              children: [
                Icon(Icons.auto_stories_outlined, size: 32, color: p.inkTertiary),
                const SizedBox(height: 8),
                const Text('No moments saved here yet', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  'A single sentence about the light, a quiet café, or a feeling stays longer than 50 photos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: p.inkSecondary),
                ),
              ],
            ),
          )
        else
          for (final entry in filtered)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: p.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LivePlacePhoto(
                    photoUrl: entry.placeId != null
                        ? LivePhotoService.instance.urlForPlace(entry.placeId!)
                        : LivePhotoService.instance.urlForArea(entry.areaId),
                    fallbackLandmarkKey: entry.areaId.contains('dxb') ? 'burj' : 'louvre',
                    accent: widget.accent,
                    height: 96,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.placeName ?? entry.areaName,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.delete_outline, size: 18, color: p.inkTertiary),
                              onPressed: () => widget.onDeleteEntry(entry.id),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: widget.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(entry.mood.label,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: widget.accent)),
                            ),
                            Text('${entry.lightTag} · ${_formatDate(entry.createdAt)}',
                                style: TextStyle(fontSize: 11.5, color: p.inkTertiary)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(entry.note, style: TextStyle(fontSize: 14, height: 1.48, color: p.ink)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// Serene right-hand diary page used on unfolded iPhone Duo for the Journal tab.
class InlineJournalComposer extends StatefulWidget {
  const InlineJournalComposer({
    super.key,
    required this.currentArea,
    required this.accent,
    required this.onSave,
  });

  final AreaModel currentArea;
  final Color accent;
  final ValueChanged<JournalEntry> onSave;

  @override
  State<InlineJournalComposer> createState() => _InlineJournalComposerState();
}

class _InlineJournalComposerState extends State<InlineJournalComposer> {
  final _noteCtrl = TextEditingController();
  JournalMood _mood = JournalMood.calm;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final lightTag = ContextualGuide.lightTagForHour(DateTime.now().hour);

    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 96),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'QUIET NOTE · ${lightTag.toUpperCase()}',
                style: TextStyle(fontSize: 11, letterSpacing: 0.5, fontWeight: FontWeight.w700, color: widget.accent),
              ),
              const SizedBox(height: 4),
              Text(
                'Near ${widget.currentArea.nameEn}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Private on this device. One honest sentence captures a place better than fifty photos.',
                style: TextStyle(fontSize: 13, height: 1.45, color: p.inkSecondary),
              ),
              const SizedBox(height: 16),
              Text('Mood right now', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.inkSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in JournalMood.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: m == _mood,
                      selectedColor: widget.accent.withValues(alpha: 0.18),
                      onSelected: (_) => setState(() => _mood = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteCtrl,
                maxLines: 6,
                decoration: InputDecoration(
                  hintText: 'Write a quiet detail — the light, a smell, a sound, a corner worth remembering…',
                  filled: true,
                  fillColor: p.surfaceMuted,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: widget.accent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    final text = _noteCtrl.text.trim();
                    widget.onSave(
                      JournalEntry(
                        id: 'j-${DateTime.now().microsecondsSinceEpoch}',
                        areaId: widget.currentArea.id,
                        areaName: widget.currentArea.nameEn,
                        mood: _mood,
                        note: text.isEmpty ? 'Paused for a quiet moment near ${widget.currentArea.nameEn}.' : text,
                        lightTag: lightTag,
                        createdAt: DateTime.now().toUtc(),
                      ),
                    );
                    _noteCtrl.clear();
                    FocusScope.of(context).unfocus();
                  },
                  icon: const Icon(Icons.edit_note, size: 19),
                  label: const Text('Save privately on device'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
