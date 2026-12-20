import 'dart:convert';
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_mirror.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

import 'app_wiring_test.dart' show FakeSecureStore, FakeServer;
import 'nav_manifest_test.dart' show payload;

class _BoardRead implements ApiTransport {
  _BoardRead(this.board);
  final ApiResult board;
  final List<ApiRequest> calls = [];
  @override
  Future<ApiResult> send(ApiRequest request) async {
    calls.add(request);
    return request.path == '/production-board' ? board : const ApiResult.ok([]);
  }
}

const _title = 'Post from the SQLite workflow mirror';
const _content = 'This board post has no task-row counterpart.';

void main() {
  setUpAll(
    () => open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open(
        Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0',
      ),
    ),
  );

  Future<AppState> openMirror({
    required ApiResult response,
    required bool seedPost,
  }) async {
    final dir = Directory.systemTemp.createTempSync('shell-board-composed');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = FakeSecureStore()..bindAccount(9);
    final sync = FakeServer()..online = false;
    final app = AppState(
      secure: store,
      storeOpener: (id, _) async =>
          LocalStore.openForAccount(directory: dir.path, userId: id, key: null),
      transportFactory: (_, _) => sync,
    );
    addTearDown(app.dispose);
    app.account = {'user_id': 9, 'name': 'Local composition test'};
    expect(await app.choosePin('1234'), isTrue);
    app.pageApi = PageApi(app: app, transport: _BoardRead(response));
    app.navRail = NavRail.tryFromCurrentJson(payload('manager'))!;
    void mirror(String type, int id, Map<String, dynamic> data) =>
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
    mirror('project', 29, {'project_id': 29, 'name': 'Local scoped project'});
    if (seedPost) {
      app.store!.setMeta(
        'stage_template',
        jsonEncode([
          {
            'template_stage_id': 14,
            'stage_number': 1,
            'stage_name': 'كونتنت',
            'stage_name_en': 'Content',
            'role': 'work',
          },
        ]),
      );
      mirror('monthly_plan', 7, {
        'plan_id': 7,
        'project_id': 29,
        'period_year': 2026,
        'period_month': 12,
      });
      mirror('workflow', 101, {
        'workflow_instance_id': 101,
        'project_id': 29,
        'monthly_plan_id': 7,
        'title': _title,
        'status': 'In Progress',
        'current_stage_instance_id': 501,
        'content_text': _content,
      });
      mirror('stage', 501, {
        'stage_instance_id': 501,
        'workflow_instance_id': 101,
        'template_stage_id': 14,
        'stage_name': 'كونتنت',
        'stage_number': 1,
      });
    }
    return app;
  }

  Future<void> showWorkspace(WidgetTester tester, AppState app, {DisplayPrefs? prefs}) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The card's lamp pulses while a stage is in progress or waiting, and an
    // infinite animation is exactly what pumpAndSettle cannot settle. The
    // platform's own reduced-motion switch stops it, which is the same path a
    // person on Windows with animations off takes.
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) => DesktopWorkspace(app: app, prefs: prefs),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'production mount draws the SQLite post, opens it, and closes details on grant removal',
    (tester) async {
      final app = await tester.runAsync(
        () => openMirror(response: const ApiResult.offline(), seedPost: true),
      );
      await showWorkspace(tester, app!);
      expect(
        app.tasks,
        isEmpty,
        reason:
            'there is deliberately no task row that could satisfy the retired gate',
      );
      final board = tester.widget<BoardScreen>(find.byType(BoardScreen)).data;
      expect(board, isA<MirrorBoardData>());
      expect(board!.cards.single.postId, 101);
      expect(board.details(101)?.monthLabel, '2026-12');
      expect(board.dragTarget(board.cards.single), isNull);
      expect(find.text(_title), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('board-open-101')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('board-post-detail')), findsOneWidget);
      // Twice on purpose: the wide card is an editor, so the caption is in
      // the field it is written in and in the preview of what is published.
      expect(find.text(_content), findsWidgets);
      final keep = app.navRail.links
          .where((item) => item.route != '/production-board')
          .toList();
      app.navRail = NavRail.fromRows(keep);
      app.seed();
      expect(
        board.cards,
        isEmpty,
        reason: 'the same account lost just the board grant',
      );
      await tester.pumpAndSettle();
      expect(app.locked, isFalse);
      expect(app.navRail.links, hasLength(18));
      expect(find.byType(BoardScreen), findsNothing);
      expect(find.byKey(const ValueKey('board-post-detail')), findsNothing);
      expect(find.text(_content), findsNothing);
    },
  );

  testWidgets(
    'project 403 withholds cached posts instead of drawing the allowed-empty state',
    (tester) async {
      final app = await tester.runAsync(
        () => openMirror(response: const ApiResult.failed(403), seedPost: true),
      );
      // The sentence below is Arabic, so this workspace is asked to open in
      // Arabic: the program's default is English now, and a test that checks an
      // Arabic sentence has to say which language it is checking.
      final prefs = DisplayPrefs(store: _MemStore());
      await prefs.load();
      await prefs.saveArabic(true);
      await showWorkspace(tester, app!, prefs: prefs);
      final board = tester.widget<BoardScreen>(find.byType(BoardScreen)).data!;
      expect(board.viewState, BoardViewState.forbidden);
      expect(find.text('مش من صلاحياتك تعمل الإجراء ده.'), findsOneWidget);
      expect(find.text(Ar.nothingOnBoard), findsNothing);
      expect(find.text(_title), findsNothing);
    },
  );

  testWidgets(
    'a valid response for an authorized empty project shows empty, not forbidden',
    (tester) async {
      final app = await tester.runAsync(
        () => openMirror(
          response: const ApiResult.ok({
            'posts': [],
            'plans': [],
            'stages': [],
            'template': [],
          }),
          seedPost: false,
        ),
      );
      await showWorkspace(tester, app!);
      final board = tester.widget<BoardScreen>(find.byType(BoardScreen)).data!;
      expect(board.viewState, BoardViewState.ready);
      // The web has no board-wide empty line: a ready board with no posts says
      // it in the column, not across the page (Desktop 1, 19 Dec 2026).
      expect(find.text(Ar.nothingOnBoard), findsNothing);
      expect(find.text('مش من صلاحياتك تعمل الإجراء ده.'), findsNothing);
    },
  );
}

/// An in-memory stand-in for the OS key store, so a test can state the
/// language it is checking without touching the platform.
class _MemStore implements KeyValueStore {
  final Map<String, String> map = {};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}
