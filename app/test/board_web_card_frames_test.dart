/// The desktop card, photographed as the program draws it: the shell at a
/// real window size, the board's columns, the card's own states and the wide
/// card it opens.
///
/// One picture per state the web card has and this card now copies: a card
/// shut, a card open on a content stage, a card open on a media stage with its
/// per-stage previews and its attach and link controls, an approved card, and
/// the wide card in Arabic and in English.
///
/// The pictures land in /downloads/frames-web/ at 1440x900, the window the
/// board is judged at. They are Flutter renders of the real widget tree with
/// fixture rows shaped like the live board's; the values are invented.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/design/desktop_tokens.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_card.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/screens/post_files.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

const _frameKey = ValueKey('frame');

Future<void> _font(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer))))
      .load();
}

const _stages = [
  BoardStage(id: 1, label: 'كونتنت', isContent: true, stageInstanceIds: {1001}),
  BoardStage(id: 2, label: 'ميديا برودكشن', stageInstanceIds: {1002}),
  BoardStage(id: 3, label: 'تصميم', stageInstanceIds: {1003}),
  BoardStage(
    id: 4,
    label: 'مراجعة',
    publishStep: BoardPublishStep.review,
    stageInstanceIds: {1004},
  ),
  BoardStage(
    id: 5,
    label: 'جاهز للنشر',
    publishStep: BoardPublishStep.readyToPublish,
    stageInstanceIds: {1005},
  ),
];

const _files = [
  PostFile(
    fileId: 'f1',
    filename: 'carousel 1.png',
    contentType: 'image/png',
    stageInstanceId: 1002,
  ),
  PostFile(
    fileId: 'f2',
    filename: 'carousel 2.png',
    contentType: 'image/png',
    stageInstanceId: 1002,
  ),
];

/// The rows the live Black Stone board carries, with the values invented.
class _Fixture extends BoardData {
  _Fixture({this.english = false});

  final bool english;
  var saved = 0;
  final drafts = <BoardPostDraft>[];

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
  List<BoardStage> get stages => english
      ? const [
          BoardStage(id: 1, label: 'Content', isContent: true, stageInstanceIds: {1001}),
          BoardStage(id: 2, label: 'Media Production', stageInstanceIds: {1002}),
          BoardStage(id: 3, label: 'Design', stageInstanceIds: {1003}),
          BoardStage(
            id: 4,
            label: 'Review',
            publishStep: BoardPublishStep.review,
            stageInstanceIds: {1004},
          ),
          BoardStage(
            id: 5,
            label: 'Ready to publish',
            publishStep: BoardPublishStep.readyToPublish,
            stageInstanceIds: {1005},
          ),
        ]
      : _stages;

  String get _month => english ? 'December 2026' : 'ديسمبر 2026';
  String _stageName(String arabic) => english
      ? const {
          'كونتنت': 'Content',
          'ميديا برودكشن': 'Media Production',
          'تصميم': 'Design',
          'مراجعة': 'Review',
        }[arabic]!
      : arabic;
  String _status(String arabic, String latin) => english ? latin : arabic;

  String stageLabelFor(int stageInstanceId) => switch (stageInstanceId) {
    1001 => _stageName('كونتنت'),
    1002 => _stageName('ميديا برودكشن'),
    _ => _stageName('تصميم'),
  };

  @override
  List<BoardPost> get cards => [
    // 1: the content card, at its writing stage.
    BoardPost(
      postId: 384,
      title: 'الاء',
      content: 'ست صور للعرض الشتوي، الكابشن جاهز والهاشتاجات متظبطة.',
      columnStageId: 1001,
      status: 'In Progress',
      projectId: 36,
      monthlyPlanId: 83,
      plannedDate: '2026-12-28',
      live: const PostLive(
        brief: 'البريف اللي بيتنفذ: نبرة دافية وصور قريبة.',
        links: ['https://example.com/brief'],
      ),
    ),
    // 2: the media card, carrying the stage previews and the two controls.
    BoardPost(
      postId: 381,
      title: 'test',
      columnStageId: 1002,
      status: 'In Progress',
      projectId: 36,
      monthlyPlanId: 83,
      live: const PostLive(files: _files),
    ),
    // 3: the design card.
    BoardPost(
      postId: 383,
      title: 'تست',
      content: 'نسخة أولى من التصميم.',
      columnStageId: 1003,
      status: 'In Progress',
      projectId: 36,
      monthlyPlanId: 83,
    ),
    // 4: the approved card, the green tick.
    BoardPost(
      postId: 394,
      title: 'black',
      content: 'hghhhjhjjjj',
      columnStageId: 1003,
      status: 'In Progress',
      projectId: 36,
      monthlyPlanId: 83,
      plannedDate: '2026-12-30',
      live: const PostLive(brief: 'بريف قصير'),
    ),
  ];

  @override
  BoardCardDetails? details(int postId) => switch (postId) {
    384 => BoardCardDetails(
      projectLabel: 'Black Stone',
      statusLabel: _status('بيتكتب، لسه ما خلصش', 'Being written'),
      monthLabel: _month,
      assignment: BoardAssignment('حسن ابو النور', stageLabel: _stageName('كونتنت')),
      signal: BoardCardSignal.active,
    ),
    381 => BoardCardDetails(
      projectLabel: 'Black Stone',
      statusLabel: _status('قيد التنفيذ', 'In progress'),
      monthLabel: _month,
      assignment: BoardAssignment('احمد عجاج', stageLabel: _stageName('ميديا برودكشن')),
      signal: BoardCardSignal.active,
    ),
    383 => BoardCardDetails(
      projectLabel: 'Black Stone',
      statusLabel: _status('قيد التنفيذ', 'In progress'),
      monthLabel: _month,
      assignment: BoardAssignment('ابراهيم الجوهرى', stageLabel: _stageName('تصميم')),
      signal: BoardCardSignal.active,
    ),
    394 => BoardCardDetails(
      projectLabel: 'Black Stone',
      statusLabel: _status('تم الاعتماد', 'Approved'),
      monthLabel: _month,
      assignment: BoardAssignment('ابراهيم الجوهرى', stageLabel: _stageName('تصميم')),
      signal: BoardCardSignal.approved,
    ),
    _ => null,
  };

  @override
  List<BoardPostStage> stagesOf(int postId) => switch (postId) {
    384 => [
      BoardPostStage(
        stageInstanceId: 1001,
        number: 1,
        name: _stageName('كونتنت'),
        status: 'Modification Required',
        stageStatus: 'Modification Required',
        performerName: 'حسن ابو النور',
      ),
    ],
    381 => [
      BoardPostStage(
        stageInstanceId: 1001,
        number: 1,
        name: _stageName('كونتنت'),
        status: 'Completed',
        stageStatus: 'Completed',
        performerName: 'مهاب',
      ),
      BoardPostStage(
        stageInstanceId: 1002,
        number: 2,
        name: _stageName('ميديا برودكشن'),
        status: 'Assigned',
        stageStatus: 'Assigned',
        performerName: 'احمد عجاج',
      ),
    ],
    383 => [
      BoardPostStage(
        stageInstanceId: 1002,
        number: 2,
        name: _stageName('ميديا برودكشن'),
        status: 'Completed',
        stageStatus: 'Completed',
        performerName: 'احمد عجاج',
      ),
      BoardPostStage(
        stageInstanceId: 1003,
        number: 3,
        name: _stageName('تصميم'),
        status: 'In Progress',
        stageStatus: 'In Progress',
        performerName: 'ابراهيم الجوهرى',
      ),
    ],
    394 => [
      BoardPostStage(
        stageInstanceId: 1003,
        number: 3,
        name: _stageName('تصميم'),
        status: 'Completed',
        stageStatus: 'Completed',
        performerName: 'ابراهيم الجوهرى',
      ),
      BoardPostStage(
        stageInstanceId: 1004,
        number: 4,
        name: _stageName('مراجعة'),
        status: 'Completed',
        stageStatus: 'Completed',
      ),
    ],
    _ => const [],
  };

  @override
  bool canCreate(int stageId) => stageId == 1;
  @override
  bool canAssign(int postId) => true;
  @override
  bool canMove(int postId) => true;
  @override
  bool canSavePost(int postId) => true;
  @override
  bool canFinishPost(int postId) => postId == 384;
  @override
  bool canFinishStage(int postId) => postId != 384;
  @override
  bool canSendToReview(int postId) => postId == 381;
  @override
  bool canReturnToWork(int postId) => true;
  @override
  bool canDeletePost(int postId) => true;
  @override
  bool canAddLink(int postId) => true;
  // The web offers "أرفق ملف" on the stage the card stands on. The desktop
  // gateway that owns the upload says whether it can: this fixture says yes so
  // the control is in the picture, and the real mirror says no until the
  // server route exists (see the note in board_data.dart).
  @override
  bool canAttachFile(int postId) => postId == 381;
  @override
  bool get canCreatePlan => true;

  @override
  Future<void> savePost(int postId, BoardPostDraft draft) async {
    saved++;
    drafts.add(draft);
    notifyListeners();
  }

  @override
  Future<void> finishPost(int postId, BoardPostDraft draft) async {}
  @override
  Future<void> finishStage(int postId) async {}
  @override
  Future<void> sendToReview(int postId) async {}
  @override
  Future<void> returnToWork(int postId) async {}
  @override
  Future<void> deletePost(int postId) async {}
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
  @override
  Future<void> createPlan(int year, int month) async {}
}

Future<void> _frame(WidgetTester tester, String name) async {
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_frameKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/downloads/frames-web')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget _shell(Widget home, {required bool ar}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: Locale(ar ? 'ar' : 'en'),
  supportedLocales: [Locale(ar ? 'ar' : 'en')],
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

void main() {
  setUpAll(() async {
    final fonts =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await _font('Roboto', '$fonts/Roboto-Regular.ttf');
    await _font('Roboto', '$fonts/Roboto-Bold.ttf');
    await _font('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
    await _font(
      'NotoKufiArabic',
      '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf',
    );
    await _font('Proxima Nova', 'assets/fonts/ProximaNova-Regular.otf');
    await _font('Proxima Nova', 'assets/fonts/ProximaNova-Bold.otf');
    await _font('Proxima Nova', 'assets/fonts/ProximaNova-Extrabold.otf');
    await _font('Cairo', 'assets/fonts/cairo-variable.ttf');
  });

  Future<void> mount(
    WidgetTester tester,
    _Fixture fixture, {
    bool ar = true,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(fixture.dispose);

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

    await tester.pumpWidget(
      RepaintBoundary(
        key: _frameKey,
        child: _shell(
          BoardScreen(app: app, data: fixture, showLegacyAppBar: false),
          ar: ar,
        ),
      ),
    );
    // The lamp pulses while a stage is being worked on, so the tree never
    // settles: pump a frame and a beat, as the other board frames do.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the board, shut cards, at 1440', (tester) async {
    await mount(tester, _Fixture());
    expect(find.byKey(const ValueKey('board-card-384')), findsOneWidget);
    await _frame(tester, 'board-1440-ar');
  });

  testWidgets('a content card open, at 1440', (tester) async {
    await mount(tester, _Fixture());
    await tester.tap(find.byKey(const ValueKey('board-expand-384')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('المحتوى (الكابشن)'), findsWidgets);
    await _frame(tester, 'card-content-open-1440-ar');
  });

  testWidgets('a media card open: previews, attach and link', (tester) async {
    await mount(tester, _Fixture());
    await tester.tap(find.byKey(const ValueKey('board-expand-381')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('معاينة المرحلة'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('board-stage-attach-1002-381')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('board-stage-link-1002-381')), findsOneWidget);
    await _frame(tester, 'card-media-open-1440-ar');
  });

  testWidgets('an approved card open, at 1440', (tester) async {
    await mount(tester, _Fixture());
    await tester.tap(find.byKey(const ValueKey('board-expand-394')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('تم الاعتماد'), findsOneWidget);
    await _frame(tester, 'card-approved-open-1440-ar');
  });

  testWidgets('the wide card, Arabic, at 1440', (tester) async {
    await mount(tester, _Fixture());
    await tester.tap(find.byKey(const ValueKey('board-open-384')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('board-post-detail')), findsOneWidget);
    await _frame(tester, 'wide-card-1440-ar');
  });

  testWidgets('the wide card, English, at 1440', (tester) async {
    await mount(tester, _Fixture(english: true), ar: false);
    await tester.tap(find.byKey(const ValueKey('board-open-384')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _frame(tester, 'wide-card-1440-en');
  });

  testWidgets('the board, English, at 1440', (tester) async {
    await mount(tester, _Fixture(english: true), ar: false);
    await tester.tap(find.byKey(const ValueKey('board-expand-381')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _frame(tester, 'board-1440-en');
  });

  /// The card alone, at the height it needs. The column is 336 tall and
  /// scrolls, so a card carrying every stage panel can only be seen whole
  /// outside it — this is the same widget, the same shell theme, no board
  /// around it.
  Future<void> mountCard(
    WidgetTester tester,
    _Fixture fixture,
    int postId, {
    bool ar = true,
  }) async {
    tester.view.physicalSize = const Size(460, 1180);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(fixture.dispose);

    final post = fixture.cards.firstWhere((c) => c.postId == postId);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _frameKey,
        child: _shell(
          Scaffold(
            backgroundColor: DesktopTokens.canvas,
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ProductionBoardCard(
                  task: post,
                  details: fixture.details(postId),
                  projectLabel: 'Black Stone',
                  ar: ar,
                  isContent: post.columnStageId == 1001,
                  columnLabel: fixture.stageLabelFor(post.columnStageId ?? 1001),
                  stages: fixture.stagesOf(postId),
                  files: post.live?.files ?? const [],
                  fileAccess: PostFileAccess.none(),
                  onOpen: () {},
                  onAssign: () {},
                  onMove: () {},
                  onSave: () {},
                  onFinishPost: () {},
                  onFinishStage: () {},
                  onSendToReview: () {},
                  onReturnToWork: () {},
                  onDelete: () {},
                  onAttachFile: fixture.canAttachFile(postId)
                      ? (_) {}
                      : null,
                  onAddLink: fixture.canAddLink(postId)
                      ? (_, __) {}
                      : null,
                ),
              ),
            ),
          ),
          ar: ar,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(ValueKey('board-expand-$postId')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the media card alone, every stage panel in the picture', (
    tester,
  ) async {
    await mountCard(tester, _Fixture(), 381);
    expect(find.text('معاينة المرحلة'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('board-stage-attach-1002-381')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('board-stage-link-1002-381')), findsOneWidget);
    await _frame(tester, 'card-alone-media-ar');
  });

  testWidgets('the content card alone, every field in the picture', (
    tester,
  ) async {
    await mountCard(tester, _Fixture(), 384);
    expect(find.text('البريف'), findsOneWidget);
    expect(find.textContaining('ميعاد النشر المخطط'), findsOneWidget);
    await _frame(tester, 'card-alone-content-ar');
  });

  testWidgets('the content card alone, English', (tester) async {
    await mountCard(tester, _Fixture(english: true), 384, ar: false);
    await _frame(tester, 'card-alone-content-en');
  });
}
