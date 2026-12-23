import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:waynote/app.dart';
import 'package:waynote/data/local/pack_database.dart';
import 'package:waynote/features/explore/explore_screen.dart';
import 'package:waynote/features/journal/journal_screen.dart';
import 'package:waynote/features/map/curated_map_screen.dart';
import 'package:waynote/features/place/place_detail_screen.dart';

// Minimal 1x1 transparent PNG so headless widget tests do not trip on stubbed HTTP 400.
final _kTransparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _FakeTileHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeHttpRequest();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _FakeHttpRequest();
}

class _FakeHttpRequest implements HttpClientRequest {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = -1;
  @override
  bool persistentConnection = true;
  @override
  bool bufferOutput = true;

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) async {}

  @override
  Future<HttpClientResponse> close() async => _FakeHttpResponse();
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  String? value(String name) => null;
  @override
  void forEach(void Function(String name, List<String> values) action) {}
}

class _FakeHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => _kTransparentPng.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  String get reasonPhrase => 'OK';
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.value(_kTransparentPng).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );
}

void main() {
  testWidgets('Waynote v0.3 serene 5-tab app renders cleanly across slab, folded Duo, and unfolded Duo', (tester) async {
    HttpOverrides.global = _FakeTileHttpOverrides();
    addTearDown(() => HttpOverrides.global = null);
    final raw = File('backend/pack_builder/uae_pilot_data.json').readAsStringSync();
    final store = WaynotePackStore.fromJsonString(raw);

    // 1. iPhone 17 Pro Max logical width (~440x956)
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(WaynoteApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Saadiyat Island'), findsWidgets);

    // Tap a "Worth seeing" item -> Place Detail opens with Open in Maps + Show on Map
    final louvreBtn = find.text('Louvre Abu Dhabi dome');
    await tester.scrollUntilVisible(louvreBtn, 120, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(louvreBtn);
    await tester.pumpAndSettle();
    expect(find.text('Open in Maps'), findsOneWidget);
    expect(find.text('Show on Map'), findsOneWidget);
    await tester.tap(find.text('Show on Map'));
    await tester.pumpAndSettle();
    expect(find.text('All Abu Dhabi'), findsOneWidget);

    // Test Journal tab: create a quiet private note
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Near Saadiyat Island'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Peaceful light beneath the dome.');
    await tester.tap(find.text('Save privately on device'));
    await tester.pumpAndSettle();
    expect(find.text('Peaceful light beneath the dome.'), findsOneWidget);

    // Test Explore & You tabs
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('You'));
    await tester.pumpAndSettle();

    // Switch peaceful theme to Oasis Sage
    await tester.tap(find.text('Oasis Sage'));
    await tester.pumpAndSettle();

    // Scroll to Arabic RTL & toggle
    final rtlTile = find.text('العربية (Arabic RTL)');
    await tester.scrollUntilVisible(rtlTile, 150, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(rtlTile);
    await tester.pumpAndSettle();
    expect(find.text('أنت'), findsWidgets);

    // 2. iPhone Duo unfolded inner screen width (~860x720 landscape-ish)
    tester.view.physicalSize = const Size(860, 720);
    await tester.pumpAndSettle();
    // On You tab unfolded, NO redundant map is shown beside settings!
    expect(find.byType(CuratedMapScreen), findsNothing);
    expect(tester.takeException(), isNull);

    // Switch back to English for crisp tab assertions on unfolded Duo
    await tester.tap(find.text('العربية (Arabic RTL)'));
    await tester.pumpAndSettle();

    // Now unfolded: Area + Map side-by-side
    await tester.tap(find.text('Now'));
    await tester.pumpAndSettle();
    expect(find.byType(CuratedMapScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Explore unfolded: Master-Detail (Explore list + inline PlaceDetailContent)
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.byType(ExploreScreen), findsOneWidget);
    expect(find.byType(PlaceDetailContent), findsOneWidget);
    expect(find.byType(CuratedMapScreen), findsNothing);
    expect(tester.takeException(), isNull);

    // Map unfolded: Full-bleed panoramic Map (no Explore list beside it)
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(find.byType(CuratedMapScreen), findsOneWidget);
    expect(find.byType(ExploreScreen), findsNothing);
    expect(tester.takeException(), isNull);

    // Journal unfolded: Timeline + InlineJournalComposer diary spread
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.byType(InlineJournalComposer), findsOneWidget);
    expect(find.byType(CuratedMapScreen), findsNothing);
    expect(tester.takeException(), isNull);

    // 3. iPhone Duo folded cover width (~356x760)
    tester.view.physicalSize = const Size(356, 760);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
