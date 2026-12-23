import 'package:material_ui/material_ui.dart';
import '../../core/theme/waynote_tokens.dart';

/// Calm two-step onboarding: ask "While Using" first, then "Always" with clear reasons.
Future<void> showPermissionOnboarding(
  BuildContext context, {
  required Color accent,
  required VoidCallback onGrantAlways,
  required VoidCallback onKeepManual,
}) {
  final p = WaynotePalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Two calm permission steps', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Text('1. "While Using" first — displays the local card and map while you browse.'),
          const SizedBox(height: 8),
          Text('2. "Always" second — lets iOS/Android wake Waynote only at area boundaries. No continuous GPS, and zero location history leaves your device.'),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  onPressed: () {
                    onGrantAlways();
                    Navigator.pop(ctx);
                  },
                  child: const Text('Continue to Always'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    onKeepManual();
                    Navigator.pop(ctx);
                  },
                  child: const Text('Manual Mode'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
