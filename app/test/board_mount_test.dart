import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/shell/board_mount.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'nav_manifest_test.dart' show payload;

class _AdapterProbe extends BoardData {
  bool wasDisposed = false;
  @override
  List<BoardPost> get cards => const [];
  @override
  List<BoardStage> get stages => const [];
  @override
  List<BoardProject> get projects => const [];
  @override
  BoardProject? get activeProject => null;
  @override
  List<BoardMonth> get months => const [];
  @override
  BoardMonth? get activeMonth => null;
  @override
  void dispose() {
    wasDisposed = true;
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'board adapter lives only while the account, session and route grant match',
    () {
      final app = AppState()..seed(userName: 'First fixture');
      addTearDown(app.dispose);
      final mount = BoardMount(app, (_) => _AdapterProbe());
      addTearDown(mount.dispose);
      expect(
        mount.acquire(),
        isNull,
        reason: 'No guessed grant on early launch.',
      );
      final rail = NavRail.tryFromCurrentJson(payload('manager'))!;
      app.navRail = rail;
      final first = mount.acquire()! as _AdapterProbe;
      expect(mount.acquire(), same(first));

      app.lockNow();
      expect(first.wasDisposed, isTrue);
      expect(mount.acquire(), isNull);
      app.navRail = rail;
      app.seed();
      final unlocked = mount.acquire()! as _AdapterProbe;
      expect(unlocked, isNot(same(first)));

      app.account = {'user_id': 21, 'name': 'Second fixture'};
      app.seed();
      expect(unlocked.wasDisposed, isTrue);
      final next = mount.acquire()! as _AdapterProbe;
      expect(next, isNot(same(unlocked)));
      app.navRail = NavRail.fromRows(
        rail.links.where((row) => row.route != '/production-board').toList(),
      );
      app.seed();
      expect(app.locked, isFalse);
      expect(app.navRail.links.length, 18);
      expect(next.wasDisposed, isTrue);
      expect(mount.acquire(), isNull);
    },
  );

  testWidgets(
    'production workspace passes the owned instance to BoardScreen and releases it',
    (tester) async {
      final app = AppState()..seed(userName: 'Fixture');
      addTearDown(app.dispose);
      app.navRail = NavRail.tryFromCurrentJson(payload('manager'))!;
      final made = <_AdapterProbe>[];
      BoardData factory(AppState _) {
        final item = _AdapterProbe();
        made.add(item);
        return item;
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnimatedBuilder(
              animation: app,
              builder: (_, _) =>
                  DesktopWorkspace(app: app, boardDataFactory: factory),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(made, hasLength(1));
      expect(
        tester.widget<BoardScreen>(find.byType(BoardScreen)).data,
        same(made.single),
      );
      final unchanged = app.navRail;
      app.seed(online: true);
      await tester.pumpAndSettle();
      expect(
        tester.widget<BoardScreen>(find.byType(BoardScreen)).data,
        same(made.single),
      );
      app.navRail = NavRail.fromRows(
        unchanged.links
            .where((row) => row.route != '/production-board')
            .toList(),
      );
      app.seed();
      expect(made.single.wasDisposed, isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(BoardScreen), findsNothing);
      expect(app.locked, isFalse);
      expect(app.navRail.links.length, 18);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
