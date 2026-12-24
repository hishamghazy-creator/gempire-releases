import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

BoardPost _card(
  int id,
  String title,
  int? stage, {
  String description = '',
  String status = 'In Progress',
  PostLive? live,
}) => BoardPost(
  postId: id,
  title: title,
  content: description,
  columnStageId: stage,
  status: status,
  live: live,
);

class _Fixture extends BoardData {
  _Fixture({
    this.ar = true,
    this.taskStage = 1,
    this.cardMonth,
    this.cardContent = '',
  });
  final String? cardMonth;
  final String cardContent;
  var approved = false;
  var allowPublish = false;
  var published = false;
  PostLive? live;
  int taskStage;
  final bool ar;
  var assigned = const BoardAssignment('مهاب');
  var assignCount = 0;
  var moveCount = 0;
  var failAssign = false;
  bool _removed = false;
  @override
  final projects = const [BoardProject(1, 'KEMI')];
  @override
  BoardProject get activeProject => projects.first;
  @override
  void selectProject(int projectId) {}
  @override
  List<BoardMonth> get months => [
    BoardMonth('2026-12', ar ? 'ديسمبر 2026' : 'December 2026'),
  ];
  @override
  BoardMonth get activeMonth => months.first;
  @override
  void selectMonth(String monthId) {}
  @override
  List<BoardStage> get stages => [
    BoardStage(
      id: 1,
      label: ar ? 'كونتنت' : 'Content',
      isContent: true,
      stageInstanceIds: const {1},
    ),
    BoardStage(
      id: 2,
      label: ar ? 'ميديا برودكشن' : 'Media Production',
      stageInstanceIds: const {2},
    ),
    BoardStage(
      id: 3,
      label: ar ? 'تصميم' : 'Design',
      stageInstanceIds: const {3},
    ),
    BoardStage(
      id: 4,
      label: ar ? 'مراجعة' : 'Review',
      publishStep: BoardPublishStep.review,
      stageInstanceIds: const {4},
    ),
    BoardStage(
      id: 5,
      label: ar ? 'جاهز للنشر' : 'Ready to Publish',
      publishStep: BoardPublishStep.readyToPublish,
      stageInstanceIds: const {5},
    ),
  ];
  @override
  List<BoardPost> get cards => [
    if (!_removed)
      _card(
        1,
        ar ? 'اختبار إسناد' : 'Assign test',
        taskStage,
        description: cardContent,
        status: published || taskStage == 6 ? 'Completed' : 'In Progress',
        live: live,
      ),
    _card(2, ar ? 'فيديو' : 'Video', 2),
    _card(3, ar ? 'تصميم البوست' : 'Post design', 3),
    _card(4, 'Morning post', 3),
  ];
  @override
  BoardCardDetails? details(int taskId) => switch (taskId) {
    1 => BoardCardDetails(
      assignment: assigned,
      statusLabel: approved
          ? 'تم الاعتماد'
          : ar
          ? 'بيتكتب، لسه ما خلصش'
          : 'Being written',
      signal: approved ? BoardCardSignal.approved : null,
      monthLabel: cardMonth,
    ),
    2 => const BoardCardDetails(signal: BoardCardSignal.warning),
    3 => BoardCardDetails(
      assignment: const BoardAssignment('إبراهيم الجوهري'),
      statusLabel: ar ? 'قيد التنفيذ' : 'In progress',
    ),
    _ => null,
  };
  @override
  bool canCreate(int stageId) => stageId == 1;
  @override
  bool canAssign(int taskId) => taskId == 1;
  @override
  bool canMove(int taskId) => taskId == 1;
  @override
  Future<List<BoardDestination>> assignmentStages(int taskId) async => [
    BoardDestination(2, stages[1].label, peopleCount: 1),
    BoardDestination(3, stages[2].label, peopleCount: 1),
  ];
  @override
  Future<List<BoardPerson>> departmentPeople(int taskId, int stageId) async =>
      stageId == 2
      ? const [BoardPerson(10, 'احمد عجاج')]
      : const [BoardPerson(11, 'مصمم')];
  @override
  Future<BoardAssignment> assign(int taskId, int stageId, int personId) async {
    if (failAssign || taskId != 1 || stageId != 2 || personId != 10)
      throw StateError('not accepted');
    assignCount++;
    assigned = BoardAssignment('احمد عجاج', stageLabel: stages[1].label);
    notifyListeners();
    return assigned;
  }

  @override
  Future<List<BoardDestination>> moveStages(int taskId) async => [
    // Offer every other stage by button in the fixture, to prove the drag
    // restriction is a separate rule rather than hidden in CanMove.
    for (final stage in stages.where((s) => s.id != taskStage))
      BoardDestination(stage.id, stage.label),
  ];
  @override
  Future<void> move(int taskId, int stageId) async {
    if (taskId != 1 || stageId == taskStage) throw StateError('not accepted');
    moveCount++;
    taskStage = stageId;
    notifyListeners();
  }

  @override
  BoardDropTarget? dragTarget(BoardPost post) {
    if (post.postId != 1 || post.columnStageId != taskStage || published)
      return null;
    if (taskStage == 4) return (kind: BoardDropKind.stage, stageId: 5);
    if (taskStage == 5 && allowPublish)
      return (kind: BoardDropKind.publish, stageId: null);
    return null;
  }

  @override
  Future<void> drop(BoardPost post, BoardDropTarget target) async {
    if (dragTarget(post) != target) throw StateError('stale');
    if (target.kind == BoardDropKind.publish) {
      published = true;
      notifyListeners();
    } else {
      await move(post.postId, target.stageId!);
    }
  }

  @override
  Future<void> createContent(int stageId, String title) async {}
  void markApproved() {
    approved = true;
    notifyListeners();
  }

  void removeCard() {
    _removed = true;
    notifyListeners();
  }
}

Future<void> _font(String family, String path) async {
  final data = File(path).readAsBytesSync();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(data)))).load();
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
    await _font(
      'NotoKufiArabic',
      '/usr/share/fonts/truetype/noto/NotoKufiArabic-Bold.ttf',
    );
    await _font('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
    // The two faces the shipped app now names (2026-12-19): the brand's Latin
    // face and the Arabic face, loaded from the app's own assets so the
    // picture is the program's type, not a system stand-in.
    for (final (_, file) in const [
      ('Thin', 'ProximaNova-Thin.otf'),
      ('Regular', 'ProximaNova-Regular.otf'),
      ('Semibold', 'ProximaNova-Semibold.otf'),
      ('Bold', 'ProximaNova-Bold.otf'),
      ('Extrabold', 'ProximaNova-Extrabold.otf'),
      ('Black', 'ProximaNova-Black.otf'),
    ]) {
      await _font('Proxima Nova', 'assets/fonts/$file');
    }
    await _font('Cairo', 'assets/fonts/cairo-variable.ttf');
  });

  Future<void> mount(WidgetTester tester, _Fixture fixture) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(fixture.dispose);
    final app = AppState();
    addTearDown(app.dispose);
    // The role gate reads the tier the server resolved at login (worker 6).
    // This harness stands for the owner looking at his own board: without a
    // tier the card is read-only and the two actions under test never draw.
    app.account = {
      'user_id': 1,
      'name': 'HISHAM GHAZY',
      'email': 'x',
      'canonical_tier': 'owner',
      'is_technical_administrator': false,
    };
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ErpTheme.build(
          fontFamily: 'Proxima Nova',
          fontFamilyFallback: const ['Cairo'],
        ),
        home: Directionality(
          textDirection: fixture.ar ? TextDirection.rtl : TextDirection.ltr,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 240, top: 47),
            child: BoardScreen(
              app: app,
              data: fixture,
              showLegacyAppBar: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choosePerson(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('board-expand-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('board-assign-1')));
    await tester.pumpAndSettle();
    expect(find.text('إسناد إلى مرحلة: اختار المرحلة'), findsOneWidget);
    expect(find.text('احمد عجاج'), findsNothing);
    await tester.tap(find.text('ميديا برودكشن (1 شغالين في المرحلة دي)'));
    await tester.pumpAndSettle();
    expect(find.text('ميديا برودكشن: مين هيشتغلها؟'), findsOneWidget);
    expect(find.text('مصمم'), findsNothing);
  }

  testWidgets('only Content has +; Arabic and English boards render', (
    tester,
  ) async {
    final fixture = _Fixture();
    await mount(tester, fixture);
    expect(find.text('+'), findsOneWidget);
    // The web's own eyebrow: ArabicStringsBoard maps Production to ورك ستيشن.
    expect(find.text('ورك ستيشن'), findsOneWidget);
    expect(find.text('خط السير'), findsNothing);
    expect(find.text('مُسند إلى مهاب'), findsOneWidget);
    await expectLater(
      find.byType(BoardScreen),
      matchesGoldenFile('goldens/board_parity_ar.png'),
    );
  });

  testWidgets('English left-to-right board render', (tester) async {
    await mount(tester, _Fixture(ar: false));
    // The word now legitimately appears more than twice: the column header,
    // the stage row and the stage panel's own label. Widened with the card,
    // not loosened around it.
    expect(find.text('Content'), findsWidgets);
    expect(find.text('Work Station'), findsOneWidget);
    await expectLater(
      find.byType(BoardScreen),
      matchesGoldenFile('goldens/board_parity_en.png'),
    );
  });

  testWidgets(
    'Assign asks stage then its people, preserves the current column and line height; Move is separate',
    (tester) async {
      final fixture = _Fixture();
      await mount(tester, fixture);
      final content = find.byKey(const ValueKey('board-column-1'));
      final card = find.byKey(const ValueKey('board-card-1'));
      final line = find.byKey(const ValueKey('board-assign-line-1'));
      final before = tester.getSize(line).height;
      await choosePerson(tester);
      await tester.tap(find.text('احمد عجاج'));
      await tester.pumpAndSettle();
      expect(fixture.assignCount, 1);
      expect(fixture.moveCount, 0);
      expect(find.descendant(of: content, matching: card), findsOneWidget);
      expect(find.text('مُسند إلى احمد عجاج · ميديا برودكشن'), findsOneWidget);
      expect(tester.getSize(line).height, before);
      expect(
        find.text(
          // The web's and the phone's sentence, word for word (2026-12-19):
          // the person, then the stage the name went to, then the card stays.
          'مسند لـ احمد عجاج على مرحلة ميديا برودكشن. الكارت فضل مكانه.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('board-expand-1')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(BoardScreen),
        matchesGoldenFile('goldens/board_parity_assigned_ar.png'),
      );
      await tester.tap(find.byKey(const ValueKey('board-expand-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('board-move-1')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('ميديا برودكشن'),
        ),
      );
      await tester.pumpAndSettle();
      expect(fixture.moveCount, 1);
      expect(find.descendant(of: content, matching: card), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('board-column-2')),
          matching: card,
        ),
        findsOneWidget,
      );
    },
  );

  Finder column(int id) =>
      find.byKey(ValueKey('board-column-${id == 6 ? 'published' : id}'));
  final card = find.byKey(const ValueKey('board-card-1'));

  Future<void> revealPublishStages(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('stage-pill-published')));
    await tester.pumpAndSettle();
  }

  test('the drag switch is on, and the roles decide what lifts', () {
    expect(kBoardDragEnabled, isTrue);
    // The switch alone lets nothing through: with no role on the template there
    // are no publish steps, so no card has a successor. The engine test owns
    // that rule; this is the reminder that the flag is not the permission.
    expect(
      publishStepsFromRoles(const []),
      isEmpty,
      reason: 'no roles, no drag, even with the switch on',
    );
  });

  for (final (source, target, label) in [(4, 5, 'جاهز للنشر')]) {
    testWidgets('the free run lifts $source -> $target and asks first', (
      tester,
    ) async {
      final fixture = _Fixture(taskStage: source);
      await mount(tester, fixture);
      await revealPublishStages(tester);
      expect(
        find.ancestor(of: card, matching: find.byType(Draggable<BoardPost>)),
        findsOneWidget,
      );
      await tester.dragFrom(
        tester.getCenter(card),
        tester.getCenter(column(target)) - tester.getCenter(card),
      );
      await tester.pumpAndSettle();
      expect(fixture.moveCount, 0, reason: 'a drop asks before it moves');
      final dialog = find.byType(SimpleDialog);
      expect(find.text('نقل إلى مرحلة: اختار المرحلة'), findsOneWidget);
      await tester.tap(find.descendant(of: dialog, matching: find.text(label)));
      await tester.pumpAndSettle();
      expect(fixture.moveCount, 1);
      expect(
        find.descendant(of: column(target), matching: card),
        findsOneWidget,
      );
    });
  }

  for (final source in [1, 2, 3, 6]) {
    testWidgets('stage $source never lifts, even with Move permission', (
      tester,
    ) async {
      final fixture = _Fixture(taskStage: source);
      await mount(tester, fixture);
      if (source == 6) await revealPublishStages(tester);
      expect(card, findsOneWidget);
      expect(
        find.ancestor(of: card, matching: find.byType(Draggable<BoardPost>)),
        findsNothing,
      );
      final drag = await tester.startGesture(tester.getCenter(card));
      await drag.moveBy(const Offset(28, 0));
      await tester.pump();
      expect(
        find.text('اختبار إسناد'),
        findsOneWidget,
        reason: 'no lift feedback',
      );
      await drag.up();
      await tester.pumpAndSettle();
      expect(fixture.moveCount, 0);
    });
  }

  // 5 is the publishing row: forward only, so nothing lifts out of it and a
  // drag towards review must do nothing at all.
  for (final (source, target) in [(4, 6), (5, 4), (5, 6)]) {
    testWidgets(
      'drag cannot go from $source to forbidden destination $target',
      (tester) async {
        final fixture = _Fixture(taskStage: source);
        await mount(tester, fixture);
        await revealPublishStages(tester);
        await tester.dragFrom(
          tester.getCenter(card),
          tester.getCenter(column(target)) - tester.getCenter(card),
        );
        await tester.pumpAndSettle();
        expect(find.byType(SimpleDialog), findsNothing);
        expect(fixture.moveCount, 0);
        expect(
          find.descendant(of: column(source), matching: card),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets(
    'card-owned month follows content before controls and keeps one line after approval',
    (tester) async {
      final fixture = _Fixture(
        cardMonth: 'نوفمبر 2026',
        cardContent: 'محتوى الكارت',
      );
      await mount(tester, fixture);
      final month = find.byKey(const ValueKey('board-card-month-1'));
      final assign = find.byKey(const ValueKey('board-assign-1'));
      final assignment = find.byKey(const ValueKey('board-assign-line-1'));
      expect(month, findsNothing, reason: 'collapsed card did not gain a row');
      await tester.tap(find.byKey(const ValueKey('board-expand-1')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(month).data,
        'نوفمبر 2026',
        reason: 'not the active December filter',
      );
      expect(tester.widget<Text>(month).maxLines, 1);
      final content = find.text('محتوى الكارت');
      expect(
        tester.getBottomLeft(assignment).dy,
        lessThan(tester.getTopLeft(content).dy),
      );
      expect(
        tester.getBottomLeft(content).dy,
        lessThan(tester.getTopLeft(month).dy),
      );
      expect(
        tester.getBottomLeft(month).dy,
        lessThanOrEqualTo(tester.getTopLeft(assign).dy),
      );
      final normalMonthHeight = tester.getSize(month).height;
      final before = tester.getTopLeft(card);
      fixture.markApproved();
      await tester.pumpAndSettle();
      expect(find.text('تم الاعتماد'), findsOneWidget);
      expect(fixture.moveCount, 0);
      expect(find.descendant(of: column(1), matching: card), findsOneWidget);
      expect(tester.getTopLeft(card), before);
      expect(tester.getSize(month).height, normalMonthHeight);
    },
  );

  testWidgets(
    'no month line from the active month when the card has no supplied month',
    (tester) async {
      await mount(tester, _Fixture(cardContent: 'محتوى الكارت'));
      await tester.tap(find.byKey(const ValueKey('board-expand-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('board-card-month-1')), findsNothing);
    },
  );

  testWidgets(
    'opens a post without a task row and shows live attachment and audit facts',
    (tester) async {
      final fixture = _Fixture(cardContent: 'Actual post content')
        ..live = const PostLive(
          files: [PostFile(fileId: '1', filename: 'evidence.pdf')],
          cancelledAt: '2026-12-17T15:12:00Z',
          cancelledBy: '7',
          skippedStageNames: ['مرحلة قديمة'],
        );
      await mount(tester, fixture);
      await tester.tap(find.byKey(const ValueKey('board-open-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('board-post-detail')), findsOneWidget);
      // The wide card holds the caption twice on purpose: the field it is
      // written in, and the preview of what the publishing station sends.
      expect(find.text('Actual post content'), findsWidgets);
      expect(find.text('evidence.pdf'), findsOneWidget);
      expect(find.textContaining('مرحلة قديمة'), findsOneWidget);
      expect(find.textContaining('2026-12-17T15:12:00Z'), findsOneWidget);
      fixture.removeCard();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('board-post-detail')), findsNothing);
      expect(find.text('evidence.pdf'), findsNothing);
    },
  );

  testWidgets(
    'a verified publish drop uses the post operation, not a stage Move',
    (tester) async {
      final fixture = _Fixture(taskStage: 5)..allowPublish = true;
      await mount(tester, fixture);
      await revealPublishStages(tester);
      await tester.dragFrom(
        tester.getCenter(card),
        tester.getCenter(column(6)) - tester.getCenter(card),
      );
      await tester.pumpAndSettle();
      expect(fixture.published, isFalse);
      // Hisham, 25 Dec 2026: the board takes the web's own wording, so the
      // publish action reads منشورة rather than the older تم النشر. The stage
      // fixtures elsewhere in this suite keep their server-supplied labels.
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('منشورة'),
        ),
      );
      await tester.pumpAndSettle();
      expect(fixture.published, isTrue);
      expect(fixture.moveCount, 0);
      expect(find.descendant(of: column(6), matching: card), findsOneWidget);
    },
  );

  testWidgets('card removed while picker is open cannot be assigned', (
    tester,
  ) async {
    final fixture = _Fixture();
    await mount(tester, fixture);
    await choosePerson(tester);
    fixture.removeCard();
    await tester.pumpAndSettle();
    await tester.tap(find.text('احمد عجاج'));
    await tester.pumpAndSettle();
    expect(fixture.assignCount, 0);
    expect(find.byKey(const ValueKey('board-card-1')), findsNothing);
  });

  testWidgets('failed assignment does not replace existing face or move card', (
    tester,
  ) async {
    final fixture = _Fixture()..failAssign = true;
    await mount(tester, fixture);
    await choosePerson(tester);
    await tester.tap(find.text('احمد عجاج'));
    await tester.pumpAndSettle();
    expect(fixture.assignCount, 0);
    expect(fixture.moveCount, 0);
    expect(find.text('مُسند إلى مهاب'), findsOneWidget);
  });
}
