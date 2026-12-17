import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

TaskRow _card(
  int id,
  String title,
  int stage, {
  bool hidden = false,
  String description = '',
}) => TaskRow(
  taskId: id,
  title: title,
  description: description,
  status: 'In Progress',
  dueDate: null,
  stageId: stage,
  syncState: 'synced',
  syncNote: null,
  hidden: hidden,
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
    BoardStage(id: 1, label: ar ? 'كونتنت' : 'Content', isContent: true),
    BoardStage(id: 2, label: ar ? 'ميديا برودكشن' : 'Media Production'),
    BoardStage(id: 3, label: ar ? 'تصميم' : 'Design'),
    BoardStage(
      id: 4,
      label: ar ? 'مراجعة' : 'Review',
      publishStep: BoardPublishStep.review,
    ),
    BoardStage(
      id: 5,
      label: ar ? 'جاهز للنشر' : 'Ready to Publish',
      publishStep: BoardPublishStep.readyToPublish,
    ),
    BoardStage(
      id: 6,
      label: ar ? 'تم النشر' : 'Published',
      publishStep: BoardPublishStep.published,
    ),
  ];
  @override
  List<TaskRow> get cards => [
    if (!_removed)
      _card(
        1,
        ar ? 'اختبار إسناد' : 'Assign test',
        taskStage,
        description: cardContent,
      ),
    _card(2, ar ? 'فيديو' : 'Video', 2),
    _card(3, ar ? 'تصميم البوست' : 'Post design', 3),
    _card(4, 'Morning post', 3),
    _card(5, 'Never show this title', 1, hidden: true),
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
  });

  Future<void> mount(WidgetTester tester, _Fixture fixture) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(fixture.dispose);
    final app = AppState();
    addTearDown(app.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ErpTheme.build(
          fontFamily: 'Roboto',
          fontFamilyFallback: const ['NotoKufiArabic'],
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
    expect(find.text('Never show this title'), findsNothing);
    expect(find.text('خط السير'), findsOneWidget);
    expect(find.text('ورك ستيشن'), findsNothing);
    expect(find.text('مُسند إلى مهاب'), findsOneWidget);
    await expectLater(
      find.byType(BoardScreen),
      matchesGoldenFile('goldens/board_parity_ar.png'),
    );
  });

  testWidgets('English left-to-right board render', (tester) async {
    await mount(tester, _Fixture(ar: false));
    expect(find.text('Content'), findsNWidgets(2));
    expect(find.text('Pipeline'), findsOneWidget);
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
      final beforeCard = tester.getSize(card).height;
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
          'تم الإسناد لقسم ميديا برودكشن للموظف احمد عجاج. الكارت فضل مكانه.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('board-expand-1')));
      await tester.pumpAndSettle();
      expect(tester.getSize(card).height, beforeCard);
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

  Finder column(int id) => find.byKey(ValueKey('board-column-$id'));
  final card = find.byKey(const ValueKey('board-card-1'));

  Future<void> revealPublishStages(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('stage-pill-6')));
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

  for (final (source, target, label) in [
    (4, 5, 'جاهز للنشر'),
  ]) {
    testWidgets('the free run lifts $source -> $target and asks first', (
      tester,
    ) async {
      final fixture = _Fixture(taskStage: source);
      await mount(tester, fixture);
      await revealPublishStages(tester);
      expect(
        find.ancestor(of: card, matching: find.byType(Draggable<TaskRow>)),
        findsOneWidget,
      );
      await tester.dragFrom(
        tester.getCenter(card),
        tester.getCenter(column(target)) - tester.getCenter(card),
      );
      await tester.pumpAndSettle();
      expect(fixture.moveCount, 0, reason: 'a drop asks before it moves');
      final dialog = find.byType(SimpleDialog);
      expect(find.text('نقل إلى مرحلة'), findsOneWidget);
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
        find.ancestor(of: card, matching: find.byType(Draggable<TaskRow>)),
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

  // 5 is the publishing row, and it is the final template row: the server's
  // move_post refuses a card standing there from going anywhere (422, "A card
  // only moves forward"), so nothing lifts out of it and a drag towards review
  // must do nothing at all. This test is the authority on the direction - the
  // handler's comment claims a free run both ways, and its code does not.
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
