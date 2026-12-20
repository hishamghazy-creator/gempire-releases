/// English frames of the real workspace, for looking at rather than inferring.
///
/// Not goldens: nothing here compares against a committed image. Run it with
/// GEMPIRE_ENGLISH_FRAMES set to a directory and it writes 1440x900 PNGs of the
/// shell as it now opens - English, with the rail and the top bar.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/screens/board_card.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/screens/post_files.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

const frame = ValueKey('english-frame');

class _MemStore implements KeyValueStore {
  final Map<String, String> map = {};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}

Future<void> _save(WidgetTester tester, String name) async {
  final dir = Platform.environment['GEMPIRE_ENGLISH_FRAMES'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    final image = await boundary.toImage();
    final encoded = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(encoded.buffer.asUint8List());
  });
}

const _files = [
  PostFile(
    fileId: 'f1',
    filename: 'EZZ 6 - carousel 1.png',
    contentType: 'image/png',
    stageInstanceId: 1046,
  ),
  PostFile(
    fileId: 'f2',
    filename: 'carousel 2.png',
    contentType: 'image/png',
    stageInstanceId: 1046,
  ),
];

/// One card carrying everything the seven areas added.
class _Combined extends BoardData {
  /// The card stands approved: every stage done, so the lamp is the web's
  /// green tick. The state is supplied by the details, as the mirror supplies
  /// it; the fixture does not have to earn it.
  static const approved = true;

  @override
  final projects = const [BoardProject(1, 'THE CREPE COMPANY')];
  @override
  BoardProject get activeProject => projects.first;
  @override
  void selectProject(int projectId) {}

  @override
  List<BoardMonth> get months => const [
    BoardMonth('2026-12', 'ديسمبر 2026', year: 2026, month: 12),
  ];
  @override
  BoardMonth get activeMonth => months.first;
  @override
  void selectMonth(String monthId) {}

  @override
  List<BoardStage> get stages => const [
    BoardStage(
      id: 1,
      label: 'كونتنت',
      isContent: true,
      stageInstanceIds: {1041},
    ),
    BoardStage(id: 2, label: 'ميديا برودكشن', stageInstanceIds: {1042}),
    BoardStage(id: 3, label: 'تصميم', stageInstanceIds: {1043}),
    BoardStage(
      id: 4,
      label: 'مراجعة',
      publishStep: BoardPublishStep.review,
      stageInstanceIds: {1044},
    ),
    BoardStage(
      id: 5,
      label: 'جاهز للنشر',
      publishStep: BoardPublishStep.readyToPublish,
      stageInstanceIds: {1045},
    ),
  ];

  @override
  List<BoardPost> get cards => [
    BoardPost(
      postId: 1,
      title: 'كاروسيل الشتاء - 6 صور',
      content: 'ست صور للعرض الشتوي.',
      columnStageId: 1042,
      // The card stays in a column that is on screen at 1440: a post whose
      // status is Completed is drawn in the Published column, which sits past
      // the right edge of this window and would leave the picture empty. The
      // lamp is supplied by the details, exactly as the mirror supplies it.
      status: 'In Progress',
      live: const PostLive(files: _files),
    ),
  ];

  @override
  BoardCardDetails? details(int taskId) => taskId == 1
      ? BoardCardDetails(
          projectLabel: 'THE CREPE COMPANY',
          monthLabel: 'ديسمبر 2026',
          statusLabel: approved ? 'تم الاعتماد' : 'بيتكتب، لسه ما خلصش',
          assignment: const BoardAssignment('مهاب', stageLabel: 'ميديا برودكشن'),
          signal: approved ? BoardCardSignal.approved : BoardCardSignal.active,
        )
      : null;

  @override
  List<BoardPostStage> stagesOf(int taskId) => taskId == 1
      ? const [
          BoardPostStage(
            stageInstanceId: 1042,
            number: 2,
            name: 'ميديا برودكشن',
            status: 'In Progress',
            stageStatus: 'In Progress',
            performerName: 'مهاب',
          ),
        ]
      : const [];

  @override
  bool canCreate(int stageId) => stageId == 1;
  @override
  bool canAssign(int taskId) => taskId == 1;
  @override
  bool canMove(int taskId) => taskId == 1;
  @override
  bool get canCreatePlan => true;

  @override
  Future<List<BoardDestination>> assignmentStages(int taskId) async => [
    BoardDestination(3, stages[2].label, peopleCount: 2),
    BoardDestination(4, stages[3].label, peopleCount: 3),
  ];
  @override
  Future<List<BoardPerson>> departmentPeople(int taskId, int stageId) async =>
      const [BoardPerson(7, 'مصمم'), BoardPerson(8, 'مصممة')];
  @override
  Future<BoardAssignment> assign(int postId, int stageId, int personId) async =>
      const BoardAssignment('مصمم', stageLabel: 'تصميم');
  @override
  Future<List<BoardDestination>> moveStages(int postId) async => [
    BoardDestination(3, stages[2].label, peopleCount: 2),
    BoardDestination(4, stages[3].label, peopleCount: 3),
  ];
  @override
  Future<void> move(int postId, int stageId) async {}
  @override
  Future<void> createContent(int stageId, String title) async {}
  @override
  Future<void> createPlan(int year, int month) async {}
}

void main() {
  setUpAll(() async {
    await (FontLoader('Cairo')..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'))).load();
    // Widget tests draw Ahem - blocks - unless a real face is registered, and a
    // frame of blocks cannot be looked at. Same stand-ins the shell render proof
    // uses: the SDK's Roboto for the Latin words, MaterialIcons for the glyphs.
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (sdk != null) {
      final latin = File('$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
      if (latin.existsSync()) {
        final bytes = latin.readAsBytesSync();
        // Two families: the app's own Latin face, and the shell's stand-in for
        // Windows' Segoe UI, which the rail and the top bar name.
        for (final family in const ['Proxima Nova', 'Segoe UI']) {
          await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
      }
      final icons = File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (icons.existsSync()) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(icons.readAsBytesSync())),
            ))
            .load();
      }
    }
  });

  Future<void> show(WidgetTester tester, String route) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // English is the default, so a fresh DisplayPrefs is exactly what the
    // program opens with. Loaded before the workspace is built, as main() does.
    final prefs = DisplayPrefs(store: _MemStore());
    await prefs.load();
    expect(prefs.arabic, isFalse);

    final app = AppState()..seed(userName: 'HISHAM GHAZY', online: true, lastSync: DateTime(2026, 12, 20, 1, 40));
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());
    addTearDown(app.dispose);

    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          // The app's own type system, which is what makes the words draw at
          // all: without a theme the test falls back to Ahem, and a frame of
          // blocks cannot be looked at.
          theme: ErpTheme.build(
            fontFamily: 'Proxima Nova',
            fontFamilyFallback: const ['Cairo'],
          ),
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          home: Scaffold(
            body: AnimatedBuilder(
              animation: app,
              builder: (_, _) => DesktopWorkspace(app: app, initialRoute: route, prefs: prefs),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }

  testWidgets('the work station with a real card', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prefs = DisplayPrefs(store: _MemStore());
    await prefs.load();
    expect(prefs.arabic, isFalse);

    final app = AppState();
    addTearDown(app.dispose);
    app.navRail = NavRail.tryFromCurrentJson(payload('manager'))!;
    app.seed(userName: 'HISHAM GHAZY', online: true, queued: 0);
    app.account = {
      'user_id': 1,
      'name': 'HISHAM GHAZY',
      'email': 'hisham@g-empire.net',
      'canonical_tier': 'owner',
      'is_technical_administrator': false,
    };
    final fixture = _Combined();

    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          theme: ErpTheme.build(
            fontFamily: 'Proxima Nova',
            fontFamilyFallback: const ['Cairo'],
          ),
          home: Scaffold(
            body: AnimatedBuilder(
              animation: app,
              builder: (_, _) => DesktopWorkspace(
                app: app,
                initialRoute: '/production-board',
                boardDataFactory: (_) => fixture,
                prefs: prefs,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byKey(const ValueKey('board-expand-1')));
    await tester.pumpAndSettle();
    await _save(tester, '04-work-station-card');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the shell on the work station', (tester) async {
    await show(tester, '/production-board');
    await _save(tester, '01-work-station');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Home page', (tester) async {
    await show(tester, '/');
    await _save(tester, '02-home');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Settings, the sleep card', (tester) async {
    await show(tester, '/settings');
    await _save(tester, '03-settings');
    await tester.pumpWidget(const SizedBox());
  });
}
