/// The combined card: one picture of the seven areas in one object.
///
/// Seven workers each built a piece of this card on its own branch and nobody
/// had ever seen them together (2026-12-19). This is that picture - the shell
/// in frame at 1440, one card carrying the lamp, the stage rows, the files
/// strip, the performer line and the two actions, and a second frame with the
/// months tree and its plan open.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/screens/board_card.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/screens/post_files.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// The shell the desktop build draws: Arabic, so the picture is laid out
/// right-to-left exactly as the shipped program lays it out.
Widget _shell(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: ErpTheme.build(
    fontFamily: 'Proxima Nova',
    fontFamilyFallback: const ['Cairo'],
  ),
  home: home,
);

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

/// The frames in test/goldens were cut in Arabic, and they still are: the
/// program's default is English now, so the test states the language it draws.
late final DisplayPrefs _arabicPrefs;

void main() {
  setUpAll(() async {
    final store = _GoldenStore()..map['settings.display.arabic'] = '1';
    _arabicPrefs = DisplayPrefs(store: store);
    await _arabicPrefs.load();
    await _loadFont(
      'Roboto',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    await _loadFont(
      'NotoKufiArabic',
      '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf',
    );
    await _loadFont(
      'MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    await _loadFont('Proxima Nova', 'assets/fonts/ProximaNova-Regular.otf');
    await _loadFont('Proxima Nova', 'assets/fonts/ProximaNova-Bold.otf');
    await _loadFont('Proxima Nova', 'assets/fonts/ProximaNova-Extrabold.otf');
    await _loadFont('Cairo', 'assets/fonts/cairo-variable.ttf');
  });

  Future<void> mount(WidgetTester tester, BoardData fixture) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final app = AppState();
    addTearDown(app.dispose);
    // The owner, as the server resolves him at login: the card's two actions
    // are his, and the role gate reads exactly this.
    app.navRail = NavRail.tryFromCurrentJson(payload('manager'))!;
    app.seed(userName: 'HISHAM GHAZY', online: true, queued: 0);
    // seed() rebuilds the account map without the role, so the role goes on
    // after it: the gate reads exactly what the login reply carries.
    app.account = {
      'user_id': 1,
      'name': 'HISHAM GHAZY',
      'email': 'hisham@g-empire.net',
      'canonical_tier': 'owner',
      'is_technical_administrator': false,
    };

    await tester.pumpWidget(
      _shell(
        DesktopWorkspace(
          app: app,
          initialRoute: '/production-board',
          boardDataFactory: (_) => fixture,
          prefs: _arabicPrefs,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the combined card, in the shell, at 1440', (tester) async {
    final fixture = _Combined();
    await mount(tester, fixture);
    // The card's body - the stage rows and the files strip - opens with the
    // arrow, as it does on the web and the phone.
    await tester.tap(find.byKey(const ValueKey('board-expand-1')));
    await tester.pumpAndSettle();

    // Every area in one card, on one screen.
    expect(find.text('مُسند إلى مهاب · ميديا برودكشن'), findsOneWidget);
    expect(find.byKey(const ValueKey('board-lamp-1')), findsOneWidget);
    // Area 4's stage rows: the row the card stands on.
    expect(find.byKey(const ValueKey('board-stage-row-1042-1')), findsOneWidget);
    // Area 3's files strip: its first tile.
    expect(find.byKey(const ValueKey('post-file-f1')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-assign-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-move-1')), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/board_combined_1440.png'),
    );
  });

  testWidgets('the combined board with the months tree and its plan open', (
    tester,
  ) async {
    final fixture = _Combined();
    await mount(tester, fixture);
    await tester.tap(find.byKey(const ValueKey('board-expand-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('board-months-strip')));
    await tester.pumpAndSettle();

    // The year tree, the month cells and the plan's own posts with their
    // stage circles: area 4's rows inside w1's panel.
    expect(find.byKey(const ValueKey('board-plan-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-month-2026-12')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-plan-post-1')), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/board_combined_plan_1440.png'),
    );
  });

  testWidgets('the card alone, at its natural height, every part visible', (
    tester,
  ) async {
    // The column is 336 tall by the web's geometry, so a card carrying all
    // seven areas scrolls inside it and the frame above can only prove the
    // top of it. This is the same card with the height it needs, so the files
    // strip and the stage rows are in the picture rather than under the fold.
    tester.view.physicalSize = const Size(420, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fixture = _Combined();
    await tester.pumpWidget(
      _shell(
        Scaffold(
          backgroundColor: const Color(0xff080809),
          // A scroll view, not a Center: the card's Column is mainAxisSize.max,
          // so a bounded box would stretch the card to the window and draw dead
          // space under its last row. Unbounded height is how the board itself
          // lays it out inside a column, and it is what makes the card hug its
          // content here.
          body: SingleChildScrollView(
            child: Center(
              child: SizedBox(
                width: 340,
                child: ProductionBoardCard(
                task: fixture.cards.first,
                details: fixture.details(1),
                projectLabel: 'THE CREPE COMPANY',
                ar: true,
                isContent: false,
                stages: fixture.stagesOf(1),
                files: _files,
                fileAccess: PostFileAccess(
                  url: (id) => 'https://example.invalid/files/$id/download',
                  headers: const {},
                  save: (id, name) async => null,
                ),
                  onOpen: () {},
                  onAssign: () {},
                  onMove: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('board-expand-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('board-lamp-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-stage-row-1042-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('post-file-f1')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-assign-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-move-1')), findsOneWidget);

    await expectLater(
      find.byType(ProductionBoardCard),
      matchesGoldenFile('goldens/board_combined_card_only.png'),
    );
  });
}

class _GoldenStore implements KeyValueStore {
  final Map<String, String> map = {};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}
