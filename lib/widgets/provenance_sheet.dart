import 'package:material_ui/material_ui.dart';
import '../core/theme/waynote_tokens.dart';
import '../data/models/fact.dart';

Future<void> showProvenanceSheet(
  BuildContext context, {
  required String title,
  required List<FactSource> sources,
  required String note,
}) {
  final p = WaynotePalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sources · $title', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(note, style: TextStyle(color: p.inkSecondary, fontSize: 13)),
          const SizedBox(height: 12),
          for (final s in sources)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surfaceMuted,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${s.sourceName} (${s.licenseId})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text('${s.sourceUrl} · ${s.retrievedAt.toIso8601String().substring(0, 10)}',
                      style: TextStyle(color: p.inkTertiary, fontSize: 12)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
