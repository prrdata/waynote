import 'package:material_ui/material_ui.dart';
import '../core/theme/waynote_tokens.dart';

Future<void> showReportMistakeSheet(
  BuildContext context, {
  required String subjectName,
  required Color accent,
  required void Function(String category, String note) onSubmit,
}) {
  final p = WaynotePalette.of(context);
  final noteCtrl = TextEditingController();
  var selected = 'Wrong hours';
  final categories = ['Wrong hours', 'Historical error', 'Closed permanently', 'Halal/Veg tag', 'Map pin off'];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Report a mistake', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('About $subjectName. No GPS history is attached.', style: TextStyle(color: p.inkSecondary, fontSize: 13)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((c) {
                final active = c == selected;
                return ChoiceChip(
                  label: Text(c),
                  selected: active,
                  selectedColor: accent.withValues(alpha: 0.18),
                  onSelected: (_) => setState(() => selected = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Share what needs fixing…',
                filled: true,
                fillColor: p.surfaceMuted,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: accent, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  onSubmit(selected, noteCtrl.text.trim());
                  Navigator.pop(ctx);
                },
                child: const Text('Queue for human review'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
