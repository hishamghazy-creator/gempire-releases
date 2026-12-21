import 'dart:async';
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

class _BoardTransport implements ApiTransport {
  _BoardTransport(this.respond);
  final Future<ApiResult> Function(ApiRequest) respond;
  final requests = <ApiRequest>[];
  @override
  Future<ApiResult> send(ApiRequest request) {
    requests.add(request);
    return respond(request);
  }
}

Map<String, dynamic> _post(
  int id, {
  int project = 29,
  int? plan = 7,
  int? stage = 501,
}) => {
  'workflow_instance_id': id,
  'project_id': project,
  'monthly_plan_id': plan,
  'title': 'Post $id',
  'status': 'In Progress',
  'current_stage_instance_id': stage,
  'content_text': 'Body $id',
};

Map<String, dynamic> _board({
  int? templateId = 15,
  bool omitTemplateId = false,
}) => {
  'template': [
    {
      'template_stage_id': 14,
      'stage_number': 1,
      'stage_name': 'كونتنت',
      'stage_name_en': 'Content',
      'role': 'work',
    },
    {
      'template_stage_id': 15,
      'stage_number': 2,
      'stage_name': 'مراجعة',
      'stage_name_en': 'Review',
      'role': 'review',
    },
    {
      'template_stage_id': 16,
      'stage_number': 3,
      'stage_name': 'جاهز للنشر',
      'stage_name_en': 'Ready to Publish',
      'role': 'publishing',
    },
  ],
  'plans': [
    {
      'plan_id': 7,
      'project_id': 29,
      'period_year': 2026,
      'period_month': 12,
      'is_archived': false,
    },
    {
      'plan_id': 8,
      'project_id': 29,
      'period_year': 2026,
      'period_month': 11,
      'is_archived': false,
    },
    {
      'plan_id': 77,
      'project_id': 30,
      'period_year': 2027,
      'period_month': 1,
      'is_archived': false,
    },
  ],
  'posts': [
    {
      ..._post(101),
      'files': [
        {'file_id': 'attachment', 'filename': 'post-note.txt'},
      ],
      'cancelled_at': '2026-12-17T15:10:00Z',
      'cancelled_by': '12',
      'skipped_stages': 'Unknown stage',
    },
    _post(102, plan: 8, stage: null),
    _post(103, project: 30),
    {..._post(104), 'is_purged': 1},
  ],
  'stages': [
    {
      'stage_instance_id': 501,
      'workflow_instance_id': 101,
      'stage_number': 1,
      'stage_name': 'كونتنت',
      if (!omitTemplateId) 'template_stage_id': templateId,
    },
  ],
};

void main() {
  setUpAll(
    () => open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open('libsqlite3.so.0'),
    ),
  );

  Future<AppState> signedIn(ApiTransport transport) async {
    final tmp = Directory.systemTemp.createTempSync('gempire-board-adapter');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final secure = FakeSecureStore()..bindAccount(9);
    final app = AppState(
      secure: secure,
      storeOpener: (id, _) async =>
          LocalStore.openForAccount(directory: tmp.path, userId: id, key: null),
      accountPathFor: (id) async => LocalStore.accountPath(tmp.path, id),
      transportFactory: (_, _) => FakeServer(),
    );
    addTearDown(app.dispose);
    app.account = {'user_id': 9, 'name': 'Test'};
    await app.choosePin('1234');
    app.pageApi = PageApi(app: app, transport: transport);
    void seed(String type, int id, Map<String, dynamic> data) =>
        app.store!.upsertEntity(
          ChangeItem(
            entityType: type,
            entityId: '$id',
            version: 1,
            updatedAt: '',
            changeKind: 'created',
            data: data,
          ),
        );
    seed('project', 29, {'project_id': 29, 'name': 'Scoped project'});
    seed('workflow', 104, _post(104));
    seed('workflow', 105, _post(105, project: 30));
    return app;
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test(
    'one scoped GET, own plan month, no cross-project or resurrected post, no write eligibility',
    () async {
      final transport = _BoardTransport(
        (request) async => ApiResult.ok(_board()),
      );
      final app = await signedIn(transport);
      final board = MirrorBoardData(app, arabic: true);
      addTearDown(board.dispose);
      await settle();
      expect(transport.requests, hasLength(1));
      expect(transport.requests.single.method, 'GET');
      expect(transport.requests.single.path, '/production-board');
      expect(transport.requests.single.query, {'project_id': '29'});
      expect(board.cards.map((p) => p.postId), [101]);
      final post = board.cards.single;
      expect(post.live!.files.single.filename, 'post-note.txt');
      expect(post.live!.cancelledBy, '12');
      expect(post.live!.skippedStageNames, ['Unknown stage']);
      expect(
        board.stages.singleWhere((s) => s.id == 15).stageInstanceIds,
        contains(501),
      );
      expect(board.details(101)!.monthLabel, '2026-12');
      // The board is no longer read-only: Assign and Move are wired to the
      // routes the web and the phone call, so a card on a loaded board can
      // be moved, and a card that is not on this board cannot (2026-12-19).
      expect(board.canMove(101), isTrue);
      expect(board.canMove(999), isFalse);
      expect(board.canAssign(101), isTrue);
      // The drag now has a destination: this card's row carries the Review
      // template row (501's template_stage_id is 15), so the free run offers
      // Ready to Publish. Until 2026-12-21 dragTarget was a stub returning
      // null and this line asserted that nothing could ever be dragged.
      expect(board.dragTarget(post),
          (kind: BoardDropKind.stage, stageId: 16));
      board.selectMonth('8');
      board.setArabic(false);
      expect(board.cards.map((p) => p.postId), [102]);
      expect(board.cards.single.columnStageId, isNull);
      expect(board.details(102)!.monthLabel, '2026-11');
      expect(transport.requests, hasLength(1));
    },
  );

  test(
    '403 does not fall back to cached cards and differs from an allowed empty board',
    () async {
      final transport = _BoardTransport(
        (_) async => const ApiResult.failed(403),
      );
      final app = await signedIn(transport);
      final board = MirrorBoardData(app, arabic: true);
      addTearDown(board.dispose);
      await settle();
      expect(board.viewState, BoardViewState.forbidden);
      expect(board.cards, isEmpty);
    },
  );

  test(
    'a stale response from the preceding account never repopulates a locked board',
    () async {
      final pending = Completer<ApiResult>();
      final transport = _BoardTransport((_) => pending.future);
      final app = await signedIn(transport);
      final board = MirrorBoardData(app, arabic: true);
      addTearDown(board.dispose);
      expect(transport.requests, hasLength(1));
      app.lockNow();
      pending.complete(ApiResult.ok(_board()));
      await settle();
      expect(board.viewState, BoardViewState.unavailable);
      expect(board.cards, isEmpty);
      expect(board.projects, isEmpty);
    },
  );

  test('a late response from the previous project is rejected', () async {
    final previous = Completer<ApiResult>();
    final current = Completer<ApiResult>();
    final transport = _BoardTransport(
      (request) => request.query['project_id'] == '29'
          ? previous.future
          : current.future,
    );
    final app = await signedIn(transport);
    app.store!.upsertEntity(
      const ChangeItem(
        entityType: 'project',
        entityId: '30',
        version: 1,
        updatedAt: '',
        changeKind: 'created',
        data: {'project_id': 30, 'name': 'Second project'},
      ),
    );
    final board = MirrorBoardData(app, arabic: true);
    addTearDown(board.dispose);
    expect(transport.requests.first.query, {'project_id': '29'});
    board.selectProject(30);
    expect(transport.requests.last.query, {'project_id': '30'});
    current.complete(
      const ApiResult.ok({
        'template': [],
        'posts': [],
        'plans': [],
        'stages': [],
      }),
    );
    await settle();
    expect(board.viewState, BoardViewState.ready);
    expect(board.cards.map((p) => p.postId), [105]);
    previous.complete(ApiResult.ok(_board()));
    await settle();
    expect(board.activeProject?.id, 30);
    expect(board.cards.map((p) => p.postId), [105]);
    expect(board.cards.single.live, isNull);
  });

  for (final (templateId, omit) in <(int?, bool)>[
    (null, false),
    (null, true),
    (999, false),
  ]) {
    test(
      'null, omitted, or unknown relation: $templateId/$omit yields no column',
      () async {
        final transport = _BoardTransport(
          (_) async => ApiResult.ok(
            _board(templateId: templateId, omitTemplateId: omit),
          ),
        );
        final app = await signedIn(transport);
        final board = MirrorBoardData(app, arabic: true);
        addTearDown(board.dispose);
        await settle();
        expect(board.cards.single.columnStageId, 501);
        expect(
          board.stages.any((s) => s.stageInstanceIds.contains(501)),
          isFalse,
        );
      },
    );
  }

  // The "+" on the content column. It used to be drawn and switched off -
  // BoardMirror answered false from canCreate and threw from createContent -
  // so pressing it did nothing at all. It now makes the two calls the web
  // makes (web-erp ProductionBoardApiService.CreateCardAsync): the post, then
  // its first stage.
  group('the content "+"', () {
    _BoardTransport transportThat({
      ApiResult Function(ApiRequest request)? onPost,
      ApiResult? projectReply,
    }) {
      final project = projectReply ??
          const ApiResult.ok({'project_id': 29, 'account_manager_user_id': 44});
      return _BoardTransport((request) async {
        if (request.method == 'GET' && request.path == '/production-board') {
          return ApiResult.ok(_board());
        }
        if (request.method == 'GET' && request.path == '/internal/projects/29') {
          return project;
        }
        if (request.method == 'POST') {
          return onPost?.call(request) ?? const ApiResult.ok({'workflow_instance_id': 900, 'stage_instance_id': 901});
        }
        return const ApiResult.failed(500);
      });
    }

    test('creates the card through the two calls the web uses', () async {
      final transport = transportThat();
      final app = await signedIn(transport);
      final board = MirrorBoardData(app, arabic: true);
      addTearDown(board.dispose);
      await settle();

      final content = board.stages.firstWhere((s) => s.isContent);
      expect(board.canCreate(content.id), isTrue,
          reason: 'a card starts on the template\'s first stage');
      expect(board.canCreate(15), isFalse,
          reason: 'the review column is not where a card starts');

      await board.createContent(content.id, '  كارت جديد  ');

      final posts = transport.requests.where((r) => r.method == 'POST').toList();
      expect(posts, hasLength(2));
      expect(posts[0].path, '/projects/29/workflows');
      expect(posts[0].body, {
        'status': 'Draft',
        'title': 'كارت جديد',
        'monthly_plan_id': 7,
      });
      expect(posts[1].path, '/workflows/900/stages');
      expect(posts[1].body, {
        'stage_number': 1,
        'stage_name': 'كونتنت',
        'status': 'Assigned',
        'performer_user_id': 44,
      });
    });

    test('a refused create throws, and no stage is sent', () async {
      final transport = transportThat(
        onPost: (request) => request.path == '/projects/29/workflows'
            ? const ApiResult.failed(409,
                message: 'An active workflow already exists for this project.')
            : const ApiResult.ok({'stage_instance_id': 901}),
      );
      final app = await signedIn(transport);
      final board = MirrorBoardData(app, arabic: true);
      addTearDown(board.dispose);
      await settle();
      final content = board.stages.firstWhere((s) => s.isContent);
      await expectLater(
        board.createContent(content.id, 'كارت جديد'),
        throwsA(isA<StateError>()),
      );
      expect(transport.requests.where((r) => r.method == 'POST'), hasLength(1));
    });

    test('a board the server refuses offers no "+"', () async {
      final transport = _BoardTransport((_) async => const ApiResult.failed(403));
      final app = await signedIn(transport);
      final board = MirrorBoardData(app, arabic: true);
      addTearDown(board.dispose);
      await settle();
      expect(board.canCreate(14), isFalse);
    });
  });
}
