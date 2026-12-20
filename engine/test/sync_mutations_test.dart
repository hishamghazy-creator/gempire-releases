/// The server half of the board's queued writes.
///
/// The desktop queues six board writes with no line. This is the server those
/// writes are replayed against: the capability entries that turn the queue on,
/// the six handlers, and the answers the client already reads (`data`,
/// `server_version`, `duplicate`, `rejected`/`business_rule`,
/// `conflict`/`conflicting_fields`).
///
/// The contract these tests pin down, and the list of what the real backend
/// still has to add, is `docs/sync-mutations.md`.
library;

import 'dart:convert';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';

var _counter = 0;

OutboxOp op(
  String entityType,
  String entityId,
  String action, {
  Map<String, dynamic> changes = const {},
  Map<String, dynamic> baseValues = const {},
  Map<String, dynamic>? body,
}) {
  _counter++;
  return OutboxOp(
    operationId: 'op-test-$_counter',
    entityType: entityType,
    entityId: entityId,
    action: action,
    payload: {
      'changes': changes,
      'base_values': baseValues,
      if (body != null) 'body': body,
    },
    baseVersion: null,
    state: 'pending',
    attempts: 0,
    createdAt: '2026-12-20T00:00:00Z',
  );
}

/// One card on its second stage, with the stage before it finished: the shape
/// every rule below is decided against.
FakeServer board() => FakeServer(
      workflows: [
        {
          'workflow_instance_id': 11,
          'project_id': 3,
          'monthly_plan_id': 5,
          'title': 'ريلز الشتاء',
          'content_text': '',
          'planned_date': '2026-12-22',
          'expected_output': 'ريلز 30 ثانية',
          'content_links': <String>[],
          'status': 'In Progress',
          'current_stage_instance_id': 102,
          'is_purged': false,
        },
      ],
      stages: [
        {
          'stage_instance_id': 101,
          'workflow_instance_id': 11,
          'stage_number': 1,
          'stage_name': 'كونتنت',
          'stage_status': 'Completed',
          'performer_user_id': 7,
        },
        {
          'stage_instance_id': 102,
          'workflow_instance_id': 11,
          'stage_number': 2,
          'stage_name': 'ميديا برودكشن',
          'stage_status': 'InProgress',
          'performer_user_id': 8,
        },
        {
          'stage_instance_id': 103,
          'workflow_instance_id': 11,
          'stage_number': 3,
          'stage_name': 'تصميم',
          'stage_status': 'Pending',
          'performer_user_id': null,
        },
      ],
    );

void main() {
  setUp(() => _counter = 0);

  group('the capabilities the client queues from', () {
    test('the six board mutations are declared, delete is not, and both types are pulled', () async {
      final server = board();
      final caps = await server.capabilities();
      for (final action in ['update', 'move', 'add_stage', 'return']) {
        expect(caps.supports('workflow', action), isTrue, reason: 'workflow/$action');
      }
      for (final action in ['assign', 'submit']) {
        expect(caps.supports('stage', action), isTrue, reason: 'stage/$action');
      }
      expect(caps.supports('workflow', 'delete'), isFalse,
          reason: 'a replayed delete can land on a card somebody else moved on');
      expect(caps.pullTypes, containsAll(<String>['workflow', 'stage']),
          reason: 'a queued board write needs the row locally to sit over');
    });

    test('the server can withhold them, and then nothing is declared', () async {
      final server = board()..declaresBoardMutations = false;
      final caps = await server.capabilities();
      expect(caps.supports('workflow', 'update'), isFalse);
      expect(caps.supports('stage', 'submit'), isFalse);
    });
  });

  group('a replay applies once', () {
    test('a post save lands once and the second send is answered duplicate', () async {
      final server = board();
      final save = op(
        'workflow',
        '11',
        'update',
        changes: {'title': 'ريلز الشتاء - النسخة التانية', 'content_text': 'كابشن جديد'},
        baseValues: {'title': 'ريلز الشتاء', 'content_text': ''},
      );

      final first = (await server.mutate([save])).single;
      expect(first.status, 'applied');
      expect(first.serverVersion, 2);
      expect(first.data?['title'], 'ريلز الشتاء - النسخة التانية');
      expect(first.data?['workflow_instance_id'], 11, reason: 'the answer is the post row');
      expect(server.applications[save.operationId], 1);

      final second = (await server.mutate([save])).single;
      expect(second.status, 'duplicate');
      expect(server.applications[save.operationId], 1, reason: 'one application, not two');
      expect(server.rows['workflow']!['11']!['title'], 'ريلز الشتاء - النسخة التانية');
      expect(server.received, [save.operationId, save.operationId]);
    });

    test('a stage hand-in lands once and the second send is answered duplicate', () async {
      final server = board();
      final submit = op('stage', '102', 'submit', body: const {'action': 'submit', 'comments': null});

      final first = (await server.mutate([submit])).single;
      expect(first.status, 'applied');
      expect(first.data?['stage_instance_id'], 102, reason: 'the answer is the stage row');
      expect(first.data?['stage_status'], 'Completed');
      expect(first.serverVersion, 2);

      final second = (await server.mutate([submit])).single;
      expect(second.status, 'duplicate');
      expect(server.applications[submit.operationId], 1);
    });

    test('a write on a record that is no longer there is refused, not applied', () async {
      final server = board();
      final gone = op('workflow', '99', 'update', changes: {'title': 'x'});
      final answer = (await server.mutate([gone])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'not_found');
      expect(server.applications, isEmpty);
    });
  });

  group('a move the board does not allow is refused with business_rule', () {
    test('moving a card backwards is refused and nothing moves', () async {
      final server = board();
      final backwards = op(
        'workflow',
        '11',
        'move',
        body: const {'stage_name': 'كونتنت', 'approve_current': true, 'stage_instance_id': 102},
      );

      final answer = (await server.mutate([backwards])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.applications, isEmpty);
      expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 102);
      expect(server.rows['stage']!['102']!['stage_status'], 'InProgress');
      expect(server.rows['stage']!['101']!['stage_status'], 'Completed');
    });

    test('moving from a stage the card has already left is refused', () async {
      final server = board();
      // The card moved to Design while this write waited: the client saw the
      // card on Media Production.
      server.rows['workflow']!['11']!['current_stage_instance_id'] = 103;
      final stale = op(
        'workflow',
        '11',
        'move',
        body: const {'stage_name': 'مراجعة', 'approve_current': true, 'stage_instance_id': 102},
      );

      final answer = (await server.mutate([stale])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 103,
          reason: 'the card stays where it actually stands');
    });

    test('moving to a stage that is not on the board is refused', () async {
      final server = board();
      final nowhere = op(
        'workflow',
        '11',
        'move',
        body: const {'stage_name': 'مونتاج', 'approve_current': true},
      );
      final answer = (await server.mutate([nowhere])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.applications, isEmpty);
    });

    test('a legal move applies, answers with the post row, and finishes the stage it leaves', () async {
      final server = board();
      final move = op(
        'workflow',
        '11',
        'move',
        body: const {'stage_name': 'تصميم', 'approve_current': true, 'stage_instance_id': 102},
      );

      final answer = (await server.mutate([move])).single;
      expect(answer.status, 'applied');
      expect(answer.data?['workflow_instance_id'], 11);
      expect(answer.data?['current_stage_instance_id'], 103);
      expect(answer.serverVersion, 2);
      expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 103);
      expect(server.rows['stage']!['102']!['stage_status'], 'Completed');
      expect(server.rows['stage']!['103']!['stage_status'], 'InProgress');
      expect(server.applications[move.operationId], 1);
    });

    test('a video post may skip Design on its way to Review', () async {
      final server = board();
      final toReview = op(
        'workflow',
        '11',
        'move',
        body: const {'stage_name': 'مراجعة', 'approve_current': true, 'stage_instance_id': 102},
      );
      final answer = (await server.mutate([toReview])).single;
      expect(answer.status, 'applied');
      expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 104);
      expect(server.rows['stage']!['104']!['stage_status'], 'InProgress');
    });
  });

  group('stale base_values is a conflict, never a silent overwrite', () {
    test('a post field someone else changed comes back conflict with the field named', () async {
      final server = board();
      // Somebody renamed the post while this save waited in the queue.
      server.rows['workflow']!['11']!['title'] = 'عنوان حد تاني كتبه';
      final save = op(
        'workflow',
        '11',
        'update',
        changes: const {'title': 'عنواني أنا'},
        baseValues: const {'title': 'ريلز الشتاء'},
      );

      final answer = (await server.mutate([save])).single;
      expect(answer.status, 'conflict');
      expect(answer.conflictingFields, ['title']);
      expect(answer.data?['title'], 'عنوان حد تاني كتبه', reason: 'the server keeps its copy');
      expect(server.rows['workflow']!['11']!['title'], 'عنوان حد تاني كتبه');
      expect(server.applications, isEmpty);
    });

    test('an assignment to a stage somebody else already named comes back conflict', () async {
      final server = board();
      server.rows['stage']!['103']!['performer_user_id'] = 4;
      final assign = op(
        'stage',
        '103',
        'assign',
        changes: const {'performer_user_id': 9},
        baseValues: const {'performer_user_id': null},
      );

      final answer = (await server.mutate([assign])).single;
      expect(answer.status, 'conflict');
      expect(answer.conflictingFields, ['performer_user_id']);
      expect(answer.data?['stage_instance_id'], 103);
      expect(server.rows['stage']!['103']!['performer_user_id'], 4);
    });

    test('a save whose base_values still match lands every field', () async {
      final server = board();
      final save = op(
        'workflow',
        '11',
        'update',
        changes: const {'title': 'عنواني أنا'},
        baseValues: const {'title': 'ريلز الشتاء'},
      );
      final answer = (await server.mutate([save])).single;
      expect(answer.status, 'applied');
      expect(answer.data?['title'], 'عنواني أنا');
      expect(answer.data?['planned_date'], '2026-12-22');
    });
  });

  group('a stage action is decided where the card actually stands', () {
    test('handing in the stage the card stands on applies and answers with the stage row', () async {
      final server = board();
      final submit = op('stage', '102', 'submit', body: const {'action': 'submit'});
      final answer = (await server.mutate([submit])).single;
      expect(answer.status, 'applied');
      expect(answer.data?['stage_instance_id'], 102);
      expect(answer.data?['stage_status'], 'Completed');
      expect(answer.serverVersion, 2);
    });

    test('handing in a stage the card is not standing on is refused', () async {
      final server = board();
      final early = op('stage', '103', 'submit', body: const {'action': 'submit'});
      final answer = (await server.mutate([early])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.rows['stage']!['103']!['stage_status'], 'Pending');
    });

    test('handing in the same stage twice is refused the second time, not applied twice', () async {
      final server = board();
      final submit = op('stage', '102', 'submit', body: const {'action': 'submit'});
      await server.mutate([submit]);
      final again = op('stage', '102', 'submit', body: const {'action': 'submit'});
      final answer = (await server.mutate([again])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.rows['stage']!['102']!['stage_status'], 'Completed');
    });

    test('a stage status cannot be set through an assignment', () async {
      final server = board();
      final sneaky = op(
        'stage',
        '103',
        'assign',
        changes: const {'stage_status': 'Completed'},
        baseValues: const {'stage_status': 'Pending'},
      );
      final answer = (await server.mutate([sneaky])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.rows['stage']!['103']!['stage_status'], 'Pending');
    });
  });

  group('return to work goes back exactly one stage', () {
    test('a card on Design comes back to Media Production, not to Content', () async {
      final server = board();
      server.rows['workflow']!['11']!['current_stage_instance_id'] = 103;
      server.rows['stage']!['102']!['stage_status'] = 'Completed';
      server.rows['stage']!['103']!['stage_status'] = 'InProgress';

      final back = op('workflow', '11', 'return', body: const <String, dynamic>{});
      final answer = (await server.mutate([back])).single;
      expect(answer.status, 'applied');
      expect(answer.data?['current_stage_instance_id'], 102);
      expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 102);
      expect(server.rows['stage']!['102']!['stage_status'], 'InProgress');
      expect(server.rows['stage']!['103']!['stage_status'], 'Pending');
      expect(server.rows['stage']!['101']!['stage_status'], 'Completed',
          reason: 'one stage back, never two');
      expect(server.applications[back.operationId], 1);
    });

    test('a card already on its first stage cannot go back further', () async {
      final server = board();
      server.rows['workflow']!['11']!['current_stage_instance_id'] = 101;
      server.rows['stage']!['101']!['stage_status'] = 'InProgress';
      final back = op('workflow', '11', 'return', body: const <String, dynamic>{});
      final answer = (await server.mutate([back])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 101);
    });
  });

  group('a stage row the card does not carry yet', () {
    test('is created with the server id and answers with the post row', () async {
      final server = board();
      final add = op(
        'workflow',
        '11',
        'add_stage',
        body: const {
          'stage_number': 4,
          'stage_name': 'مراجعة',
          'status': 'Assigned',
          'performer_user_id': 9,
        },
      );

      final answer = (await server.mutate([add])).single;
      expect(answer.status, 'applied');
      expect(answer.data?['workflow_instance_id'], 11, reason: 'a workflow verb answers with the post');
      expect(server.rows['stage']!['104']?['stage_name'], 'مراجعة');
      expect(server.rows['stage']!['104']?['performer_user_id'], 9);
      expect(server.applications[add.operationId], 1);

      // And the next pull carries it, so the card can be drawn with it.
      final page = await server.changes(entityType: 'stage');
      expect(page.items.map((i) => i.entityId), contains('104'));
    });

    test('is refused when the card already carries that stage', () async {
      final server = board();
      final duplicate = op(
        'workflow',
        '11',
        'add_stage',
        body: const {'stage_number': 3, 'stage_name': 'تصميم', 'status': 'Assigned', 'performer_user_id': 9},
      );
      final answer = (await server.mutate([duplicate])).single;
      expect(answer.status, 'rejected');
      expect(answer.code, 'business_rule');
      expect(server.rows['stage']!['103']!['performer_user_id'], isNull,
          reason: 'naming a person on an existing stage is an assign, not a new row');
    });
  });

  group('one handler, two ways in', () {
    test('a direct route and a queued write run the same code and reach the same row', () async {
      final direct = board();
      final answer = await direct.post(
        '/production-board/posts/11/move',
        {'stage_name': 'تصميم', 'approve_current': true, 'stage_instance_id': 102},
      );
      expect(answer['status'], 'applied');
      expect(direct.rows['workflow']!['11']!['current_stage_instance_id'], 103);

      final queued = board();
      await queued.mutate([
        op('workflow', '11', 'move',
            body: const {'stage_name': 'تصميم', 'approve_current': true, 'stage_instance_id': 102}),
      ]);
      expect(queued.rows['workflow']!['11']!['current_stage_instance_id'], 103);
    });

    test('a direct route refuses what the queued write refuses', () async {
      final server = board();
      await expectLater(
        server.post('/production-board/posts/11/move', {'stage_name': 'كونتنت', 'approve_current': true}),
        throwsA(isA<SyncCallException>()),
      );
      expect(server.rows['workflow']!['11']!['current_stage_instance_id'], 102);
    });
  });

  group('the answer the client parses', () {
    test('the documented wire shape reads back as the client expects', () {
      // This is the JSON the real server has to produce; the fake returns the
      // same fields as objects. Locking the names here is what makes the
      // backend port mechanical rather than a renegotiation.
      final applied = MutationOutcome.fromJson(jsonDecode(jsonEncode({
        'operation_id': 'op-1',
        'status': 'applied',
        'server_version': 7,
        'data': {'workflow_instance_id': 11, 'title': 'x'},
      })) as Map<String, dynamic>);
      expect(applied.status, 'applied');
      expect(applied.serverVersion, 7);
      expect(applied.data?['workflow_instance_id'], 11);

      final conflict = MutationOutcome.fromJson(jsonDecode(jsonEncode({
        'operation_id': 'op-2',
        'status': 'conflict',
        'server_version': 8,
        'data': {'workflow_instance_id': 11, 'title': 'theirs'},
        'error': {
          'code': 'version_conflict',
          'message': 'The record changed on the server.',
          'conflicting_fields': ['title'],
        },
      })) as Map<String, dynamic>);
      expect(conflict.conflictingFields, ['title']);

      final rejected = MutationOutcome.fromJson(jsonDecode(jsonEncode({
        'operation_id': 'op-3',
        'status': 'rejected',
        'error': {'code': 'business_rule', 'message': 'The card has moved.'},
      })) as Map<String, dynamic>);
      expect(rejected.code, 'business_rule');
      expect(rejected.message, 'The card has moved.');
    });
  });
}
