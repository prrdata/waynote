import 'package:material_ui/material_ui.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/calm_themes.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/waynote_tokens.dart';
import '../../data/models/location_health.dart';
import 'permission_onboarding.dart';

/// Clean, low-clutter "You" hub uniting:
/// - Peaceful theme swatches + Auto/Light/Dark appearance
/// - Plain-English Arrival Sensing (replacing cryptic Health jargon)
/// - Trip Mode launcher, quiet preferences & collapsed Advanced/Privacy drawer
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.health,
    required this.strings,
    required this.accent,
    required this.selectedTheme,
    required this.appearance,
    required this.paused,
    required this.quietHours,
    required this.halalOnly,
    required this.vegOnly,
    required this.isArabic,
    required this.tripCount,
    required this.journalCount,
    required this.onSelectTheme,
    required this.onSelectAppearance,
    required this.onTogglePause,
    required this.onToggleQuietHours,
    required this.onToggleHalal,
    required this.onToggleVeg,
    required this.onToggleArabic,
    required this.onPickManualArea,
    required this.onOpenTrips,
    required this.onDeleteLocalData,
    required this.onOpenSimulator,
    this.onGrantAlways,
    this.onOpenOsSettings,
    this.twoColumn = false,
  });

  final LocationHealthSnapshot health;
  final WaynoteStrings strings;
  final Color accent;
  final CalmThemeId selectedTheme;
  final AppearancePref appearance;
  final bool paused;
  final bool quietHours;
  final bool halalOnly;
  final bool vegOnly;
  final bool isArabic;
  final int tripCount;
  final int journalCount;
  final ValueChanged<CalmThemeId> onSelectTheme;
  final ValueChanged<AppearancePref> onSelectAppearance;
  final VoidCallback onTogglePause;
  final VoidCallback onToggleQuietHours;
  final VoidCallback onToggleHalal;
  final VoidCallback onToggleVeg;
  final VoidCallback onToggleArabic;
  final VoidCallback onPickManualArea;
  final VoidCallback onOpenTrips;
  final VoidCallback onDeleteLocalData;
  final VoidCallback onOpenSimulator;
  final VoidCallback? onGrantAlways;
  final VoidCallback? onOpenOsSettings;
  final bool twoColumn;

  Color _swatchColor(CalmThemeId id) {
    switch (id) {
      case CalmThemeId.cityAuto:
        return const Color(0xFF1F7A7A);
      case CalmThemeId.sandstone:
        return const Color(0xFFB5684A);
      case CalmThemeId.oasisSage:
        return const Color(0xFF3E6F5B);
      case CalmThemeId.lagoonMist:
        return const Color(0xFF3B6982);
      case CalmThemeId.desertLinen:
        return const Color(0xFF9A7331);
      case CalmThemeId.twilightInk:
        return const Color(0xFF5A5D85);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final autoOn = health.permission == LocationPermissionState.always;
    final statusHeadline = health.samsungDeepSleepDetected
        ? 'Battery saver is pausing wakes'
        : autoOn
            ? 'All set — quiet arrival notes are on'
            : 'Manual mode — browse freely';
    final statusSub = health.samsungDeepSleepDetected
        ? 'Add Waynote to Never sleeping apps so arrival notes wake calmly.'
        : 'No continuous GPS. Your location history never leaves this phone.';
    final statusColor = health.samsungDeepSleepDetected
        ? p.bad
        : autoOn
            ? p.ok
            : p.warn;

    final moodCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Mood & Colors', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(selectedTheme.tagline, style: TextStyle(fontSize: 12, color: p.inkTertiary)),
                  ],
                ),
              ),
              SegmentedButton<AppearancePref>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: [
                  for (final a in AppearancePref.values)
                    ButtonSegment(value: a, label: Text(a.label, style: const TextStyle(fontSize: 11.5))),
                ],
                selected: {appearance},
                onSelectionChanged: (s) => onSelectAppearance(s.first),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final t in CalmThemeId.values)
                TactilePressable(
                  onTap: () => onSelectTheme(t),
                  semanticLabel: '${t.label} theme',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: selectedTheme == t ? accent.withValues(alpha: 0.14) : p.surfaceMuted,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selectedTheme == t ? accent : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: _swatchColor(t),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(t.label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    final arrivalCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: statusColor.withValues(alpha: 0.14),
                child: Icon(
                  health.samsungDeepSleepDetected
                      ? Icons.battery_alert_rounded
                      : autoOn
                          ? Icons.check_rounded
                          : Icons.touch_app_outlined,
                  size: 20,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(statusHeadline, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(statusSub, style: TextStyle(fontSize: 12.5, color: p.inkSecondary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _CalmCheckRow(
            title: 'Arrival sensing',
            value: autoOn ? 'Automatic' : 'Manual only',
            hint: 'Wakes gently at new areas',
            ok: autoOn,
            palette: p,
          ),
          const Divider(height: 16),
          _CalmCheckRow(
            title: 'Area accuracy',
            value: health.preciseLocation ? 'Sharp' : 'Approximate',
            hint: 'Separates nearby districts',
            ok: health.preciseLocation,
            palette: p,
          ),
          const Divider(height: 16),
          _CalmCheckRow(
            title: 'Battery comfort',
            value: health.samsungDeepSleepDetected
                ? 'Restricted'
                : health.lowPowerMode
                    ? 'Low Power'
                    : 'Friendly',
            hint: health.samsungDeepSleepDetected
                ? 'Settings → Battery → Never sleeping apps'
                : 'Uses region cues, not live GPS',
            ok: !health.samsungDeepSleepDetected && (health.platformName == 'iOS' || health.batteryOptimizationIgnored),
            palette: p,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent, padding: const EdgeInsets.symmetric(vertical: 11)),
                  onPressed: () => showPermissionOnboarding(
                    context,
                    accent: accent,
                    onGrantAlways: onGrantAlways ?? () {},
                    onKeepManual: onPickManualArea,
                  ),
                  child: Text(autoOn ? 'Review setup' : 'Set up'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 11)),
                  onPressed: onPickManualArea,
                  child: Text(strings.manualArea),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final tripCard = TactilePressable(
      onTap: onOpenTrips,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.line),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: accent.withValues(alpha: 0.14),
              child: Icon(Icons.flight_takeoff_rounded, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Trip Mode & Offline Packs', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                  Text('$tripCount trip saved · Prepare packs on Wi-Fi',
                      style: TextStyle(fontSize: 12, color: p.inkSecondary)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: p.inkTertiary),
          ],
        ),
      ),
    );

    final prefsCard = Material(
      color: p.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: p.line),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            SwitchListTile(
              title: const Text('Pause arrival notes', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              value: paused,
              onChanged: (_) => onTogglePause(),
            ),
            SwitchListTile(
              title: const Text('Quiet hours (22:00–08:00)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              value: quietHours,
              onChanged: (_) => onToggleQuietHours(),
            ),
            SwitchListTile(
              title: const Text('Halal dining filter', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              value: halalOnly,
              onChanged: (_) => onToggleHalal(),
            ),
            SwitchListTile(
              title: const Text('Vegetarian filter', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              value: vegOnly,
              onChanged: (_) => onToggleVeg(),
            ),
            SwitchListTile(
              title: const Text('العربية (Arabic RTL)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              value: isArabic,
              onChanged: (_) => onToggleArabic(),
            ),
          ],
        ),
      ),
    );

    final privacyCard = Material(
      color: p.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: p.line),
      ),
      child: ExpansionTile(
        title: const Text('Privacy & Advanced', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${health.platformName} · ${health.activeGeofenceCount}/${health.osGeofenceLimit} active region slots · $journalCount private journal notes (0 bytes uploaded).',
              style: TextStyle(fontSize: 12, color: p.inkSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onOpenSimulator,
                icon: const Icon(Icons.science_outlined, size: 17),
                label: const Text('Debug Location Simulator'),
              ),
              if (onOpenOsSettings != null)
                OutlinedButton(onPressed: onOpenOsSettings, child: const Text('OS Settings')),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: p.bad, side: BorderSide(color: p.bad)),
              onPressed: onDeleteLocalData,
              child: Text(strings.deleteLocalData),
            ),
          ),
        ],
      ),
    );

    if (twoColumn) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Text(strings.youTab,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    moodCard,
                    const SizedBox(height: 14),
                    arrivalCard,
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    tripCard,
                    const SizedBox(height: 14),
                    prefsCard,
                    const SizedBox(height: 14),
                    privacyCard,
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(strings.youTab,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        moodCard,
        const SizedBox(height: 14),
        arrivalCard,
        const SizedBox(height: 14),
        tripCard,
        const SizedBox(height: 14),
        prefsCard,
        const SizedBox(height: 14),
        privacyCard,
      ],
    );
  }
}

class _CalmCheckRow extends StatelessWidget {
  const _CalmCheckRow({
    required this.title,
    required this.value,
    required this.hint,
    required this.ok,
    required this.palette,
  });

  final String title;
  final String value;
  final String hint;
  final bool ok;
  final WaynotePalette palette;

  @override
  Widget build(BuildContext context) {
    final c = ok ? palette.ok : palette.warn;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              Text(hint, style: TextStyle(fontSize: 11.5, color: palette.inkTertiary)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
          child: Text(value, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c)),
        ),
      ],
    );
  }
}
