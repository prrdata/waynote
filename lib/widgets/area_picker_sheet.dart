import 'package:material_ui/material_ui.dart';
import '../core/theme/waynote_tokens.dart';
import '../data/models/area.dart';

Future<void> showAreaPickerSheet(
  BuildContext context, {
  required List<AreaModel> areas,
  required bool isArabic,
  required Color accent,
  required ValueChanged<AreaModel> onPick,
}) {
  final p = WaynotePalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text('Choose area manually', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 8),
        for (final a in areas)
          ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            tileColor: p.surfaceMuted,
            title: Text(a.displayName(isArabic), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Level ${a.level.rank} · ${a.displaySubtitle(isArabic)}', style: TextStyle(color: p.inkSecondary, fontSize: 12)),
            trailing: Icon(Icons.chevron_right, color: accent),
            onTap: () {
              onPick(a);
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}
