/// The card as the web draws it: the wide card's fields, the stage panels with
/// their chips, and the card's own buttons.
///
/// Words and keys only — no goldens. Every worker in this round adds to the
/// same card, and a picture of it from one branch is not a fact about another.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_card.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/screens/post_files.dart';
import 'package:gempire_desktop/src/theme.dart';

const _frameKey = ValueKey('frame');

class _Fixture extends BoardData {
  final drafts = <BoardPostDraft>[];
  var saved = 0;

  @override
  final projects = const [BoardProject(36, 'Black Stone')];
  @override
  BoardProject get activeProject => projects.first;
  @override
  void selectProject(int projectId) {}
  @override
  List<BoardMonth> get months => const [
    BoardMonth('83', 'ديسمبر 2026', year: 2026, month: 12),
  ];
  @override
  BoardMonth get activeMonth => months.first;
  @override
  void selectMonth(String monthId) {}
  @override
  List<BoardStage> get stages => const [
    BoardStage(id: 1, label: 'كونتنت', isContent: true, stageInstanceIds: {1001}),
    BoardStage(id: 2, label: 'ميديا برودكشن', stageInstanceIds: {1002}),
    BoardStage(id: 3, label: 'تصميم', stageInstanceIds: {1003}),
    BoardStage(id: 4, label: 'مراجعة', stageInstanceIds: {1004}),
  ];
  @override
  List<BoardPost> get cards => [
    BoardPost(
      postId: 394,
      title: 'black',
      content: 'hghhhjhjjjj',
      columnStageId: 1003,
      status: 'In Progress',
      projectId: 36,
      monthlyPlanId: 83,
      plannedDate: '2026-12-28',
      live: const PostLive(
        brief: 'البريف اللي بيتنفذ',
        links: ['https://example.com/brief'],
        files: [
          PostFile(
            fileId: 'f1',
            filename: 'EZZ 6.png',
            contentType: 'image/png',
            stageInstanceId: 1003,
          ),
        ],
      ),
    ),
  ];
  @override
  BoardCardDetails? details(int postId) => const BoardCardDetails(
    projectLabel: 'Black Stone',
    statusLabel: 'قيد التنفيذ',
    monthLabel: 'ديسمبر 2026',
    assignment: BoardAssignment('ابراهيم الجوهرى', stageLabel: 'تصميم'),
    signal: BoardCardSignal.active,
  );
  @override
  List<BoardPostStage> stagesOf(int postId) => const [
    BoardPostStage(
      stageInstanceId: 1001,
      number: 1,
      name: 'كونتنت',
      status: 'Completed',
      performerName: 'مهاب',
    ),
    BoardPostStage(
      stageInstanceId: 1002,
      number: 2,
      name: 'ميديا برودكشن',
      status: 'Assigned',
      performerName: 'احمد عجاج',
    ),
    BoardPostStage(
      stageInstanceId: 1003,
      number: 3,
      name: 'تصميم',
      status: 'Modification Required',
      performerName: 'ابراهيم الجوهرى',
    ),
  ];
  @override
  bool canSavePost(int postId) => true;
  @override
  bool canAddLink(int postId) => true;
  @override
  bool canDeletePost(int postId) => true;
  @override
  bool canMove(int postId) => true;
  @override
  bool canAssign(int postId) => true;
  @override
  bool canFinishStage(int postId) => true;
  @override
  bool canReturnToWork(int postId) => true;
  @override
  bool canCreate(int stageId) => false;
  @override
  Future<void> savePost(int postId, BoardPostDraft draft) async {
    saved++;
    drafts.add(draft);
    notifyListeners();
  }
  @override
  Future<void> deletePost(int postId) async {}
  @override
  Future<void> finishStage(int postId) async {}
  @override
  Future<void> returnToWork(int postId) async {}
  @override
  Future<List<BoardDestination>> assignmentStages(int postId) async => const [];
  @override
  Future<List<BoardPerson>> departmentPeople(int postId, int stageId) async =>
      const [];
  @override
  Future<BoardAssignment> assign(int postId, int stageId, int personId) async =>
      const BoardAssignment('مصمم');
  @override
  Future<List<BoardDestination>> moveStages(int postId) async => const [];
  @override
  Future<void> move(int postId, int stageId) async {}
  @override
  Future<void> createContent(int stageId, String title) async {}
}

Future<void> _font(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer))))
      .load();
}

Future<void> _frame(WidgetTester tester, String name) async {
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_frameKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/downloads/frames')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    final fonts =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await _font('Roboto', '$fonts/Roboto-Regular.ttf');
    await _font('Roboto', '$fonts/Roboto-Bold.ttf');
    await _font(
      'NotoKufiArabic',
      '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf',
    );
    await _font('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
    await _font('Proxima Nova', 'assets/fonts/ProximaNova-Regular.otf');
    await _font('Proxima Nova', 'assets/fonts/ProximaNova-Bold.otf');
    await _font('Proxima Nova', 'assets/fonts/ProximaNova-Extrabold.otf');
    await _font('Cairo', 'assets/fonts/cairo-variable.ttf');
  });

  Future<void> mount(WidgetTester tester, _Fixture fixture, {Size? size}) async {
    tester.view.physicalSize = size ?? const Size(1280, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(fixture.dispose);
    final app = AppState();
    addTearDown(app.dispose);
    app.account = {
      'user_id': 1,
      'name': 'HISHAM GHAZY',
      'email': 'x',
      'canonical_tier': 'owner',
      'is_technical_administrator': false,
    };
    await tester.pumpWidget(
      RepaintBoundary(
        key: _frameKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ErpTheme.build(
            fontFamily: 'Proxima Nova',
            fontFamilyFallback: const ['Cairo'],
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: BoardScreen(app: app, data: fixture, showLegacyAppBar: false),
          ),
        ),
      ),
    );
    // The lamp pulses while somebody is working (the web's 1.8s pulse), so
    // the tree never settles: pump a frame and a beat instead.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the opened card carries the web card, not a flat list', (
    tester,
  ) async {
    final fixture = _Fixture();
    await mount(tester, fixture);
    await tester.tap(find.byKey(const ValueKey('board-expand-394')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // 6: the caption under its own label, and its empty state is a sentence.
    expect(find.text('المحتوى (الكابشن)'), findsOneWidget);
    expect(find.text('hghhhjhjjjj'), findsOneWidget);
    // 4: the planned publish day.
    expect(find.textContaining('ميعاد النشر المخطط'), findsOneWidget);
    expect(find.textContaining('28 ديسمبر 2026'), findsOneWidget);
    // 5: the brief.
    expect(find.text('البريف'), findsOneWidget);
    expect(find.text('البريف اللي بيتنفذ'), findsOneWidget);
    // 8: the stage chip in the meta.
    expect(find.byKey(const ValueKey('board-card-stage-394')), findsOneWidget);
    // 3: one panel per stage, each with its own chip.
    expect(find.byKey(const ValueKey('board-stage-row-1001-394')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-stage-row-1002-394')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-stage-row-1003-394')), findsOneWidget);
    expect(find.text('✓ خلص'), findsOneWidget);
    expect(find.text('جديد'), findsOneWidget);
    expect(find.text('محتاج تعديل'), findsOneWidget);
    // 7: the file is on its own stage, not in one strip for the card.
    expect(find.byKey(const ValueKey('post-file-f1')), findsOneWidget);
    // 2: the card's buttons.
    expect(find.byKey(const ValueKey('board-save-394')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-finish-stage-394')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-return-394')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-delete-394')), findsOneWidget);
    expect(find.text('حذف'), findsOneWidget);

    await _frame(tester, 'board-ar');
  });

  testWidgets('the card alone, at the height it needs', (tester) async {
    tester.view.physicalSize = const Size(430, 1150);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _frameKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ErpTheme.build(
            fontFamily: 'Proxima Nova',
            fontFamilyFallback: const ['Cairo'],
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              backgroundColor: const Color(0xff080809),
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ProductionBoardCard(
                    task: fixture.cards.first,
                    details: fixture.details(394),
                    projectLabel: 'Black Stone',
                    ar: true,
                    isContent: false,
                    columnLabel: 'تصميم',
                    stages: fixture.stagesOf(394),
                    files: fixture.cards.first.live!.files,
                    fileAccess: PostFileAccess.none(),
                    onOpen: () {},
                    onAssign: () {},
                    onMove: () {},
                    onSave: () {},
                    onFinishStage: () {},
                    onReturnToWork: () {},
                    onDelete: () {},
                    onAddLink: (row, link) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('board-expand-394')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _frame(tester, 'card-expanded-ar');
  });

  testWidgets('the open icon opens the wide card and it saves what it holds', (
    tester,
  ) async {
    final fixture = _Fixture();
    await mount(tester, fixture);
    await tester.tap(find.byKey(const ValueKey('board-open-394')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey('board-post-detail')), findsOneWidget);
    for (final label in [
      'عنوان المهمة',
      'المحتوى (الكابشن)',
      'تاريخ التخطيط/النشر',
      'البريف',
      'كما سيُنشر',
      'اللينكات',
      'صور مرجعية',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('تخطي بدون حفظ'), findsOneWidget);
    expect(find.textContaining('هذا هو الشكل الذي ترسله محطة النشر'), findsOneWidget);
    expect(find.textContaining('للناس اللي بتنفذ مش للنشر'), findsOneWidget);
    expect(find.byKey(const ValueKey('board-wide-count')), findsOneWidget);

    await _frame(tester, 'card-wide-ar');

    await tester.enterText(
      find.byKey(const ValueKey('board-wide-title')),
      'عنوان جديد',
    );
    await tester.tap(find.byKey(const ValueKey('board-wide-save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.saved, 1);
    expect(fixture.drafts.single.title, 'عنوان جديد');
    expect(fixture.drafts.single.plannedDate, '2026-12-28');
    expect(fixture.drafts.single.brief, 'البريف اللي بيتنفذ');

    await tester.tap(find.byKey(const ValueKey('board-wide-skip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('board-post-detail')), findsNothing);
  });
}
