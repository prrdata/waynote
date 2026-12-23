import 'package:material_ui/material_ui.dart';
import 'app.dart';
import 'data/local/pack_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await WaynotePackStore.loadBundledPilot();
  runApp(WaynoteApp(store: store));
}
