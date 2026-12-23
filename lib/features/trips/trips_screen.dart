import 'package:material_ui/material_ui.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/trip.dart';
import '../../engine/booking_parser.dart';
import '../../engine/trip_reminders.dart';

class TripsScreen extends StatelessWidget {
  const TripsScreen({
    super.key,
    required this.trips,
    required this.accent,
    required this.onRefreshPack,
    required this.onAddTrip,
    this.onScheduleReminder,
  });

  final List<TripModel> trips;
  final Color accent;
  final ValueChanged<String> onRefreshPack;
  final void Function(String destination, String packRegionId) onAddTrip;
  final void Function(TripModel trip)? onScheduleReminder;

  void _openAddTrip(BuildContext context) {
    final p = WaynotePalette.of(context);
    final ctrl = TextEditingController(text: 'EY212 BOM -> AUH 26 Dec 21:30');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add trip or paste shared booking', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Parsed locally on your phone — Waynote never reads your inbox.',
                style: TextStyle(fontSize: 12.5, color: p.inkSecondary)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'e.g. Abu Dhabi or EY212 BOM -> AUH',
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
                  final parsed = BookingShareParser.parse(ctrl.text);
                  if (parsed != null) {
                    onAddTrip(parsed.destinationCity, parsed.packRegionId);
                  }
                  Navigator.pop(ctx);
                },
                child: const Text('Save trip & prompt Wi-Fi pack'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Trip Mode', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _openAddTrip(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add / Share'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Download city packs on Wi-Fi before departure', style: TextStyle(color: p.inkSecondary, fontSize: 13)),
        const SizedBox(height: 12),
        for (final t in trips)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.destinationCity, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('Last updated: ${t.lastUpdated.toIso8601String().substring(0, 16).replaceFirst('T', ' ')} UTC',
                    style: TextStyle(fontSize: 12, color: p.inkTertiary)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: p.surfaceMuted, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(TripReminderCopy.titleFor(t.destinationCity),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text(TripReminderCopy.bodyFor(city: t.destinationCity, packReady: t.packDownloaded),
                          style: TextStyle(fontSize: 12.5, color: p.inkSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      onPressed: () => onRefreshPack(t.id),
                      child: Text(t.packDownloaded ? 'Refresh pack (Wi-Fi)' : 'Download pack (Wi-Fi)'),
                    ),
                    OutlinedButton(
                      onPressed: () => onScheduleReminder?.call(t),
                      child: const Text('Test reminder'),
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
