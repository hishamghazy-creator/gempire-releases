import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_mirror.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

import 'app_wiring_test.dart' show FakeSecureStore, FakeServer;

late _Transport lastTransport;

class _Transport implements ApiTransport {
  _Transport(this.payload);
  final Map<String, dynamic> payload;
  final requests = <ApiRequest>[];
  @override
  Future<ApiResult> send(ApiRequest request) async {
    requests.add(request);
    return ApiResult.ok(payload);
  }
}

Map<String, dynamic> _stage(
  int id,
  int post,
  int number,
  String name,
  int? templateId, {
  String status = 'Completed',
}) => {
  'stage_instance_id': id,
  'workflow_instance_id': post,
  'stage_number': number,
  'stage_name': name,
  'status': status,
  'stage_status': status,
  'template_stage_id': templateId,
  'performer_user_id': 44,
};

Map<String, dynamic> _post(int id, int stageInstance) => {
  'workflow_instance_id': id,
  'project_id': 29,
  'monthly_plan_id': 7,
  'title': 'Post $id',
  'status': 'In Progress',
  'current_stage_instance_id': stageInstance,
};

/// Five template rows with the roles the server sends: three work stages, the
/// review row, and the publishing row.
Map<String, dynamic> _payload() => {
  'template': [
    {'template_stage_id': 14, 'stage_number': 1, 'stage_name': 'كونتنت', 'stage_name_en': 'Content', 'role': 'work'},
    {'template_stage_id': 17, 'stage_number': 2, 'stage_name': 'ميديا برودكشن', 'stage_name_en': 'Media Production', 'role': 'work'},
    {'template_stage_id': 18, 'stage_number': 3, 'stage_name': 'تصميم', 'stage_name_en': 'Design', 'role': 'work'},
    {'template_stage_id': 15, 'stage_number': 4, 'stage_name': 'مراجعة', 'stage_name_en': 'Review', 'role': 'review'},
    {'template_stage_id': 16, 'stage_number': 5, 'stage_name': 'جاهز للنشر', 'stage_name_en': 'Ready to Publish', 'role': 'publishing'},
  ],
  'plans': [
    {'plan_id': 7, 'project_id': 29, 'period_year': 2026, 'period_month': 12, 'is_archived': false},
  ],
  'posts': [
    _post(201, 1204),
    _post(202, 1203),
    _post(203, 1299),
    _post(204, 1205),
  ],
  'stages': [
    // 201: through Design, standing on Review.
    _stage(1201, 201, 1, 'كونتنت', 14),
    _stage(1202, 201, 2, 'ميديا برودكشن', 17),
    _stage(1203, 201, 3, 'تصميم', 18),
    _stage(1204, 201, 4, 'مراجعة', 15, status: 'InProgress'),
    // 202: standing on Design.
    _stage(1211, 202, 1, 'كونتنت', 14),
    _stage(1212, 202, 2, 'ميديا برودكشن', 17),
    _stage(1203, 202, 3, 'تصميم', 18, status: 'InProgress'),
    // 203: a row this board cannot place - no template relation, a name the
    // template does not carry. This is the shape that used to resolve to -1.
    _stage(1299, 203, 1, 'مرحلة قديمة', null, status: 'InProgress'),
    // 204: standing on Ready to Publish.
    _stage(1221, 204, 1, 'كونتنت', 14),
    _stage(1222, 204, 2, 'ميديا برودكشن', 17),
    _stage(1223, 204, 3, 'تصميم', 18),
    _stage(1224, 204, 4, 'مراجعة', 15),
    _stage(1205, 204, 5, 'جاهز للنشر', 16, status: 'InProgress'),
  ],
};

void main() {
  setUpAll(
    () => open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open('libsqlite3.so.0'),
    ),
  );

  Future<MirrorBoardData> board() async {
    final tmp = Directory.systemTemp.createTempSync('gempire-move-rule');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final app = AppState(
      secure: FakeSecureStore()..bindAccount(9),
      storeOpener: (id, _) async =>
          LocalStore.openForAccount(directory: tmp.path, userId: id, key: null),
      accountPathFor: (id) async => LocalStore.accountPath(tmp.path, id),
      transportFactory: (_, _) => FakeServer(),
    );
    addTearDown(app.dispose);
    app.account = {'user_id': 9, 'name': 'Test'};
    await app.choosePin('1234');
    lastTransport = _Transport(_payload());
    app.pageApi = PageApi(app: app, transport: lastTransport);
    app.store!.upsertEntity(
      const ChangeItem(
        entityType: 'project',
        entityId: '29',
        version: 1,
        updatedAt: '',
        changeKind: 'created',
        data: {'project_id': 29, 'name': 'Black Stone'},
      ),
    );
    final mirror = MirrorBoardData(app, arabic: true);
    addTearDown(mirror.dispose);
    await Future<void>.delayed(Duration.zero);
    return mirror;
  }

  List<int> ids(List<BoardDestination> stages) => [for (final s in stages) s.id];

  test('a card in Review is offered the column ahead, and nothing behind it',
      () async {
    final b = await board();
    expect(ids(await b.moveStages(201)), [16],
        reason: 'Review may only go on to Ready to Publish');
    expect(b.acceptsDrop(b.cards.firstWhere((c) => c.postId == 201),
            (kind: BoardDropKind.stage, stageId: 16)),
        isTrue);
    for (final behind in [14, 17, 18]) {
      expect(b.acceptsDrop(b.cards.firstWhere((c) => c.postId == 201),
              (kind: BoardDropKind.stage, stageId: behind)),
          isFalse,
          reason: 'stage $behind is behind Review');
    }
  });

  test('a card in Design goes forward to Review and not back', () async {
    final b = await board();
    expect(ids(await b.moveStages(202)), [15]);
    final card = b.cards.firstWhere((c) => c.postId == 202);
    expect(b.acceptsDrop(card, (kind: BoardDropKind.stage, stageId: 15)), isTrue);
    expect(b.acceptsDrop(card, (kind: BoardDropKind.stage, stageId: 17)), isFalse);
    expect(b.acceptsDrop(card, (kind: BoardDropKind.stage, stageId: 14)), isFalse);
  });

  test('a card in Ready to Publish may go back to Review and nowhere else',
      () async {
    final b = await board();
    expect(ids(await b.moveStages(204)), [15],
        reason: 'the review <-> publishing free run is the only way back');
    final card = b.cards.firstWhere((c) => c.postId == 204);
    expect(b.acceptsDrop(card, (kind: BoardDropKind.stage, stageId: 15)), isTrue);
    expect(b.acceptsDrop(card, (kind: BoardDropKind.stage, stageId: 18)), isFalse);
  });

  test('a card the board cannot place is offered no move at all', () async {
    final b = await board();
    expect(await b.moveStages(203), isEmpty,
        reason: 'an unplaceable card must not be offered every column');
    expect(await b.assignmentStages(203), isEmpty);
    expect(b.dragTarget(b.cards.firstWhere((c) => c.postId == 203)), isNull);
    expect(
      b.acceptsDrop(b.cards.firstWhere((c) => c.postId == 203),
          (kind: BoardDropKind.stage, stageId: 17)),
      isFalse,
    );
  });

  test('the drag and the Move picker never disagree', () async {
    final b = await board();
    const all = [14, 17, 18, 15, 16];
    for (final card in b.cards) {
      final offered = ids(await b.moveStages(card.postId)).toSet();
      for (final stage in all) {
        expect(
          b.acceptsDrop(card, (kind: BoardDropKind.stage, stageId: stage)),
          offered.contains(stage),
          reason: 'card ${card.postId}, stage $stage: the gesture and the '
              'button must answer the same',
        );
      }
    }
  });

  test('the published column takes the card standing on the publish row, and '
      'nothing else', () async {
    final b = await board();
    final ready = b.cards.firstWhere((c) => c.postId == 204);
    expect(b.acceptsDrop(ready, (kind: BoardDropKind.publish, stageId: null)),
        isTrue,
        reason: 'this is the only route to publishing the web has');
    expect(b.acceptsDrop(ready, (kind: BoardDropKind.publish, stageId: 16)),
        isFalse);
    final design = b.cards.firstWhere((c) => c.postId == 202);
    expect(design.postId, 202);
    expect(b.acceptsDrop(design, (kind: BoardDropKind.publish, stageId: null)),
        isFalse,
        reason: 'only a card at Ready to Publish may be published');
  });

  test('dropping into Published completes the card through the transitions '
      'route', () async {
    final b = await board();
    final ready = b.cards.firstWhere((c) => c.postId == 204);
    await b.drop(ready, (kind: BoardDropKind.publish, stageId: null));
    final sent = lastTransport.requests.lastWhere((r) => r.method == 'POST');
    expect(sent.path, '/workflows/204/transitions');
    expect(sent.body, {
      'status': 'Completed',
      'reason': null,
      'expected_status': 'In Progress',
    });
  });
}
