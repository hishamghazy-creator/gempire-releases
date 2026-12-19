import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_desktop/src/shell/sidebar_rail.dart';
import 'package:gempire_desktop/src/shell/workspace_chrome.dart';

import 'nav_manifest_test.dart' show payload;

const shellFrame = ValueKey('verified-shell-frame');

Future<void> saveRender(
  WidgetTester tester,
  String name, {
  bool railOnly = false,
}) async {
  final dir = Platform.environment['GEMPIRE_SHELL_RENDER_DIR'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(shellFrame),
    );
    final image = await boundary.toImage();
    final encoded = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    File('$dir/$name.png').writeAsBytesSync(encoded.buffer.asUint8List());
  });
}

Widget insideFrame(Widget child, {bool arabic = true}) => RepaintBoundary(
  key: shellFrame,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: workspaceTheme(arabic),
    home: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Cairo',
    )..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'))).load();
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (sdk != null) {
      // Widget tests use Ahem unless a real font is explicitly registered.
      // This Linux proof uses a visible stand-in for Windows' Segoe UI.
      final latin = File(
        '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      );
      if (latin.existsSync()) {
        await (FontLoader('Segoe UI')..addFont(
              Future.value(ByteData.sublistView(latin.readAsBytesSync())),
            ))
            .load();
      }
      final material = File(
        '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (material.existsSync()) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(material.readAsBytesSync())),
            ))
            .load();
      }
    }
  });
  test('shared SVG exports keep class masks and brand fills in Flutter', () {
    final reports = File(
      'assets/web_icons/financial-reports.svg',
    ).readAsStringSync();
    final brand = File('assets/web_icons/g-icon.svg').readAsStringSync();
    expect(inlineIconPresentation(reports), contains('fill-rule="evenodd"'));
    expect(inlineIconPresentation(brand), contains('fill="#ebc81a"'));
    expect(inlineIconPresentation(brand), contains('fill="#fff"'));
    expect(inlineIconPresentation(brand), isNot(contains('<style')));
    expect(
      File('assets/web_icons/financial-reports.svg').readAsStringSync(),
      reports,
    );
  });
  testWidgets(
    '1440px rail proof: Projects stream closed and open using shared icons and styling',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final owner = NavRail.tryFromCurrentJson(payload('owner'))!;
      final row = owner.links.singleWhere((item) => item.permissionScoped);
      final response = Completer<List<ScopedProject>?>();
      var calls = 0;
      await tester.pumpWidget(
        insideFrame(
          DesktopShell(
            manifest: owner,
            chromeTheme: workspaceTheme,
            colors: workspaceColors,
            icons: workspaceIcon,
            brandMark: workspaceBrand(),
            accountName: 'حساب تجريبي',
            online: true,
            syncLabel: 'تمت مزامنة كل التغييرات',
            unread: 3,
            notifications: const [],
            body: (context, destination, arabic, _) => Align(
              alignment: AlignmentDirectional.topStart,
              child: Padding(
                padding: const EdgeInsets.all(42),
                child: Text(
                  destination.label?.forLanguage(arabic) ?? '',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
            ),
            initialRoute: '/production-board',
            version: '1.3.144',
            onSignOut: () {},
            onSleep: () {},
            loadProjects: () {
              calls++;
              return response.future;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('rail-group-${row.groupCode}')));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(tester.getSize(find.byType(SidebarRail)).width, 240);
      expect(tester.getTopLeft(find.byType(SidebarRail)).dx, 1200);
      await saveRender(tester, 'shell-owner-projects-closed');

      await tester.tap(find.byKey(ValueKey('${row.linkId}:disclose')));
      await tester.pumpAndSettle();
      expect(calls, 1);
      response.complete([
        (id: 17, label: 'مشروع تجريبي أ', amUserId: null),
        (id: 18, label: 'مشروع تجريبي ب', amUserId: null),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('مشروع تجريبي أ'), findsOneWidget);
      expect(find.text('مشروع تجريبي ب'), findsOneWidget);
      await saveRender(tester, 'shell-owner-projects-open');
    },
  );

  for (final role in ['owner', 'manager']) {
    for (final arabic in [true, false]) {
      testWidgets(
        'expanded reference parity ($role, ${arabic ? 'Arabic' : 'English'})',
        (tester) async {
          final manifest = NavRail.tryFromCurrentJson(payload(role))!;
          tester.view.physicalSize = Size(1440, role == 'owner' ? 3000 : 1400);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final c = workspaceColors;
          await tester.pumpWidget(
            insideFrame(
              Directionality(
                textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SidebarRail(
                      manifest: manifest,
                      arabic: arabic,
                      icons: workspaceIcon,
                      surface: c.surface,
                      border: c.border,
                      strong: c.strong,
                      muted: c.muted,
                      accent: c.accent,
                      selectedFill: c.selectedFill,
                      expandedGroups: manifest.groups
                          .map((g) => g.code)
                          .toSet(),
                      onToggleGroup: (_) {},
                      onNavigate: (_) {},
                      route: '/preview',
                      onToggleProjects: (_) {},
                      onProject: (_, _) {},
                      version: '1.3.144',
                    ),
                    const Expanded(child: SizedBox()),
                  ],
                ),
              ),
              arabic: arabic,
            ),
          );
          await tester.pumpAndSettle();
          expect(manifest.links.length, role == 'owner' ? 57 : 19);
          expect(
            tester.getTopLeft(find.byType(SidebarRail)).dx,
            arabic ? 1200 : 0,
          );
          expect(find.text(arabic ? 'الإعدادات' : 'Settings'), findsOneWidget);
          await saveRender(
            tester,
            'rail-$role-${arabic ? 'ar' : 'en'}',
            railOnly: true,
          );
        },
      );
    }
  }
}
