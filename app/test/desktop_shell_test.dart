import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_desktop/src/shell/sidebar_rail.dart';

import 'nav_manifest_test.dart' show payload;

void main() {
  const colors = (
    surface: Colors.black,
    bar: Colors.black,
    overlay: Colors.black,
    border: Colors.grey,
    strong: Colors.white,
    muted: Colors.grey,
    accent: Colors.orange,
    selectedFill: Colors.brown,
    ok: Colors.green,
    warn: Colors.amber,
    badge: Colors.red,
  );

  testWidgets(
    'explicit disclosure is lazy and project body routing picks the right link',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final manifest = NavRail.fromJson(payload('manager'));
      final link = manifest.links.singleWhere((item) => item.permissionScoped);
      var fetches = 0;
      final response = Completer<List<ScopedProject>?>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopShell(
              manifest: manifest,
              colors: colors,
              icons: (_, size, color) => SizedBox.square(dimension: size),
              brandMark: const SizedBox(),
              body: (_, destination, __, ___) =>
                  Text('${destination.linkId}:${destination.route}'),
              accountName: 'Test',
              online: true,
              syncLabel: 'Synced',
              unread: 0,
              notifications: const [],
              onSignOut: () {},
              onSleep: () {},
              loadProjects: () {
                fetches++;
                return response.future;
              },
            ),
          ),
        ),
      );
      expect(fetches, 0);
      await tester.tap(find.byKey(ValueKey('rail-group-${link.groupCode}')));
      await tester.pumpAndSettle();
      expect(fetches, 0);
      await tester.tap(find.byKey(ValueKey('${link.linkId}:disclose')));
      await tester.pumpAndSettle();
      expect(fetches, 1);
      response.complete([(id: 17, label: 'Visible project')]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visible project'));
      await tester.pumpAndSettle();
      expect(find.text('${link.linkId}:/projects/17'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('${link.linkId}:disclose')));
      await tester.pumpAndSettle();
      expect(find.text('Visible project'), findsNothing);
      await tester.tap(find.byKey(ValueKey('${link.linkId}:disclose')));
      await tester.pumpAndSettle();
      expect(fetches, 1);
    },
  );
}
