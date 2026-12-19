/// The two pieces of the card that live inside the monthly plan and under the
/// card itself: the row of stage circles and the card's stage rows.
///
/// Rendered at the same 1440 width the desktop build runs at, in the app's own
/// Arabic shell, against a fixed board so the picture is the same every run.
/// `--update-goldens` writes the PNGs under test/goldens/.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/theme.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

class _Board extends BoardData {
  _Board();

  @override
  final projects = const [BoardProject(1, 'KEMI')];
  @override
  BoardProject get activeProject => projects.first;
  @override
  void selectProject(int projectId) {}
  @override
  List<BoardMonth> get months => const [
    BoardMonth('2026-12', 'ديسمبر 2026'),
    BoardMonth('2026-11', 'نوفمبر 2026'),
  ];
  @override
  BoardMonth get activeMonth => months.first;
  @override
  void selectMonth(String monthId) {}
  @override
  List<BoardStage> get stages => const [
    BoardStage(id: 1, label: 'كونتنت', isContent: true, stageInstanceIds: {1}),
    BoardStage(id: 2, label: 'ميديا برودكشن', stageInstanceIds: {2}),
    BoardStage(id: 3, label: 'تصميم', stageInstanceIds: {3}),
    BoardStage(id: 4, label: 'مراجعة', stageInstanceIds: {4}),
    BoardStage(id: 5, label: 'جاهز للنشر', stageInstanceIds: {5}),
    BoardStage(id: 6, label: 'تم النشر', stageInstanceIds: {6}),
  ];
  @override
  List<BoardPost> get cards => const [
    BoardPost(
      postId: 101,
      title: 'منتج جديد',
      columnStageId: 1,
      status: 'Draft',
      projectId: 1,
      monthlyPlanId: 1,
    ),
    BoardPost(
      postId: 102,
      title: 'ريلز العيد',
      columnStageId: 3,
      status: 'In Progress',
      projectId: 1,
      monthlyPlanId: 1,
    ),
    BoardPost(
      postId: 103,
      title: 'بوست الخميس',
      columnStageId: 6,
      status: 'Completed',
      projectId: 1,
      monthlyPlanId: 1,
    ),
  ];
  @override
  bool canCreate(int stageId) => false;
  @override
  bool canAssign(int postId) => false;
  @override
  bool canMove(int postId) => false;
  @override
  Future<List<BoardDestination>> assignmentStages(int postId) async => const [];
  @override
  Future<List<BoardPerson>> departmentPeople(int postId, int stageId) async =>
      const [];
  @override
  Future<BoardAssignment> assign(int postId, int stageId, int personId) async =>
      throw UnsupportedError('read-only fixture');
  @override
  Future<List<BoardDestination>> moveStages(int postId) async => const [];
  @override
  Future<void> move(int postId, int stageId) async =>
      throw UnsupportedError('read-only fixture');
  @override
  Future<void> createContent(int stageId, String title) async =>
      throw UnsupportedError('read-only fixture');

  @override
  BoardCardDetails? details(int postId) =>
      const BoardCardDetails(projectLabel: 'KEMI', monthLabel: 'ديسمبر 2026');
  @override
  List<BoardPostStage> stagesOf(int postId) => switch (postId) {
    101 => const [
      BoardPostStage(
        stageInstanceId: 11,
        number: 1,
        name: 'كونتنت',
        status: 'In Progress',
      ),
    ],
    102 => const [
      BoardPostStage(
        stageInstanceId: 21,
        number: 1,
        name: 'كونتنت',
        status: 'Completed',
      ),
      BoardPostStage(
        stageInstanceId: 22,
        number: 2,
        name: 'ميديا برودكشن',
        status: 'Approved',
      ),
      BoardPostStage(
        stageInstanceId: 23,
        number: 3,
        name: 'تصميم',
        status: 'In Progress',
      ),
    ],
    _ => const [
      BoardPostStage(
        stageInstanceId: 31,
        number: 1,
        name: 'كونتنت',
        status: 'Completed',
      ),
      BoardPostStage(
        stageInstanceId: 32,
        number: 2,
        name: 'ميديا برودكشن',
        status: 'Completed',
      ),
      BoardPostStage(
        stageInstanceId: 33,
        number: 3,
        name: 'تصميم',
        status: 'Completed',
      ),
      BoardPostStage(
        stageInstanceId: 34,
        number: 4,
        name: 'مراجعة',
        status: 'Completed',
      ),
      BoardPostStage(
        stageInstanceId: 35,
        number: 5,
        name: 'جاهز للنشر',
        status: 'Completed',
      ),
    ],
  };
}

void main() {
  setUpAll(() async {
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
  });

  Future<AppState> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final app = AppState();
    app.seed(
      userName: 'HISHAM GHAZY',
      online: true,
      queued: 0,
      lastSync: DateTime(2026, 12, 19, 20, 55),
    );
    addTearDown(app.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ErpTheme.build(
          fontFamily: 'Roboto',
          fontFamilyFallback: const ['NotoKufiArabic'],
        ),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: BoardScreen(app: app, data: _Board()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('the monthly plan: the stage circles with the current one marked', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('الشهور ›'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(BoardScreen),
      matchesGoldenFile('goldens/board_plan_1440.png'),
    );
  });

  testWidgets('the card: its stage rows under the card face', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('board-expand-102')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(BoardScreen),
      matchesGoldenFile('goldens/board_card_stages_1440.png'),
    );
  });
}
