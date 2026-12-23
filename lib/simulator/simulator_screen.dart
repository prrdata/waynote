import 'package:material_ui/material_ui.dart';
import '../core/theme/waynote_tokens.dart';
import '../data/models/area.dart';
import '../engine/rule_engine.dart';
import '../simulator/simulation_scenarios.dart';

class SimulatorScreen extends StatefulWidget {
  const SimulatorScreen({
    super.key,
    required this.areas,
    required this.accent,
    this.onTriggerNotification,
  });

  final List<AreaModel> areas;
  final Color accent;
  final void Function(String title, String body)? onTriggerNotification;

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  final List<String> _log = [];

  void _run(AcceptanceScenarioSpec spec) {
    final engine = QuietArrivalEngine(areas: widget.areas, config: spec.config);
    final lines = <String>['— ${spec.title} —'];
    for (final obs in spec.observations) {
      final dec = engine.process(obs);
      lines.add('[${dec.kind.name}] ${dec.reason}');
      if (dec.notification != null) {
        widget.onTriggerNotification?.call(dec.notification!.title, dec.notification!.body);
      }
    }
    if (spec.extraVerdict != null) {
      lines.add(spec.extraVerdict!);
    }
    lines.add('OS limit: ${spec.osLimitationNote}');
    lines.add('Fallback: ${spec.fallbackNote}');
    setState(() {
      _log
        ..clear()
        ..addAll(lines);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = WaynotePalette.of(context);
    final scenarios = AcceptanceScenarios.all();

    return Scaffold(
      appBar: AppBar(title: const Text('Location Simulator (11)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_log.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: p.surfaceMuted, borderRadius: BorderRadius.circular(18)),
              child: Text(_log.join('\n'), style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            ),
          for (final s in scenarios)
            Card(
              color: p.surface,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.line)),
              child: ListTile(
                title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(s.summary),
                trailing: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: widget.accent),
                  onPressed: () => _run(s),
                  child: const Text('Run'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
