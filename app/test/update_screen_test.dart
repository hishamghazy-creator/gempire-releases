import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/pin_gate.dart';
import 'package:gempire_desktop/src/screens/update_screen.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_desktop/src/updater.dart';
import 'package:gempire_desktop/src/widgets/update_banner.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'app_wiring_test.dart' show FakeSecureStore;
import 'update_banner_test.dart' show loadFonts;
import 'package:gempire_desktop/src/settings/display_prefs.dart';

class _StagedTransport implements UpdateTransport {
  final result = Completer<void>();
  final bytes = List<int>.filled(100, 9);
  bool fail = false;
  int downloads = 0;

  @override
  Future<String> readText(Uri uri) async => jsonEncode({
    'channel': 'windows-desktop',
    'version': '1.3.138',
    'build': 1,
    'url': 'https://example.invalid/setup.exe',
    'sha256': sha256.convert(bytes).toString(),
    'size': bytes.length,
  });

  @override
  Future<int> download(
    Uri uri,
    File target, {
    void Function(int, int)? onProgress,
    UpdateCancellation? cancellation,
  }) async {
    downloads++;
    onProgress?.call(46, bytes.length);
    await Future.any([
      result.future,
      if (cancellation != null) cancellation.whenCancelled,
    ]);
    cancellation?.check();
    if (fail) throw const SocketException('test connection closed');
    await target.writeAsBytes(bytes);
    return bytes.length;
  }
}

void main() {
  setUp(() => uiLanguage = () => true);
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

  setUpAll(loadFonts);
  const frameKey = ValueKey('update-frame');

  Future<void> render(WidgetTester tester, String state) async {
    final folder = Platform.environment['GEMPIRE_UPDATE_RENDER_DIR'];
    if (folder == null) return;
    await tester.pump();
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(frameKey),
      );
      final image = await boundary.toImage();
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      image.dispose();
      File(
        '$folder/update-$state.png',
      ).writeAsBytesSync(png.buffer.asUint8List());
    });
  }

  void use1440(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget shell(Widget body) => RepaintBoundary(
    key: frameKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ErpTheme.build(
        fontFamily: 'Roboto',
        fontFamilyFallback: const ['NotoKufiArabic'],
      ),
      home: body,
    ),
  );

  testWidgets(
    'real screen from quiet entry through checking, progress and failed retry',
    (tester) async {
      use1440(tester);
      final tmp = Directory.systemTemp.createTempSync('gempire-update-ui');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final channel = _StagedTransport();
      final app = AppState()..updatesEnabled = true;
      addTearDown(app.dispose);
      app.updater = Updater(
        currentVersion: '1.3.137+3',
        transport: channel,
        rolledBackFile: () async =>
            File('${tmp.path}/rolled-back-versions.txt'),
        updatesDirectory: () async => tmp,
      );
      await tester.pumpWidget(
        shell(
          Scaffold(
            body: Column(children: [UpdateBanner(app: app)]),
          ),
        ),
      );
      await tester.tap(find.text(Ar.updatesTitle));
      await tester.pumpAndSettle();
      expect(find.text(Ar.updateNoOffer), findsOneWidget);
      expect(find.text(Ar.updateInstallNow), findsNothing);
      await render(tester, '01-no-update');

      await tester.runAsync(app.checkForUpdates);
      await tester.pumpAndSettle();
      expect(find.text(Ar.updateInstallNow), findsOneWidget);
      expect(channel.downloads, 0);
      await render(tester, '02-available');

      await tester.runAsync(() async {
        await tester.tap(find.text(Ar.updateInstallNow));
        for (var i = 0; i < 100 && channel.downloads == 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('46%'), findsOneWidget);
      expect(find.text(Ar.updateCancelDownload), findsOneWidget);
      await render(tester, '03-downloading');

      await tester.runAsync(() async {
        channel.fail = true;
        channel.result.complete();
        for (var i = 0; i < 100 && app.updateInstalling; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text(Ar.updateFailed), findsOneWidget);
      expect(find.text(Ar.updateRetry), findsOneWidget);
      expect(channel.downloads, 1);
      await render(tester, '04-failed-retry');
    },
  );

  testWidgets(
    'skip list is quiet, explicit screen opens it, PIN gate offers the same door',
    (tester) async {
      use1440(tester);
      final tmp = Directory.systemTemp.createTempSync('gempire-rollback-ui');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final marker = File('${tmp.path}/rolled-back-versions.txt')
        ..writeAsStringSync('1.3.138+1\n');
      final channel = _StagedTransport();
      final app = AppState(secure: FakeSecureStore())..updatesEnabled = true;
      addTearDown(app.dispose);
      app.updater = Updater(
        currentVersion: '1.3.137+3',
        transport: channel,
        rolledBackFile: () async => marker,
        updatesDirectory: () async => tmp,
      );
      await tester.runAsync(app.checkForUpdates);
      await tester.pumpWidget(
        shell(
          Scaffold(
            body: Column(children: [UpdateBanner(app: app)]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(Ar.updateDetails), findsNothing);
      await tester.tap(find.text(Ar.updatesTitle));
      await tester.pumpAndSettle();
      expect(find.text(Ar.installAnyway), findsOneWidget);
      expect(channel.downloads, 0);
      await render(tester, '05-rolled-back');
      await tester.tap(find.text(Ar.updateClose));
      await tester.pumpAndSettle();

      app.fileBlocked = SchemaTooNewException(
        fileVersion: 15,
        buildVersion: 14,
      );
      await tester.pumpWidget(
        shell(
          Builder(
            builder: (context) => PinGateScreen(
              app: app,
              onInstallAnyway: () => showUpdateScreen(context, app),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(Ar.fileNewerBody), findsOneWidget);
      expect(find.textContaining('1.3.138 (1)'), findsOneWidget);
      expect(find.text(Ar.installOfferedVersion), findsOneWidget);
      await render(tester, '06-newer-data');
      await tester.tap(find.text(Ar.installOfferedVersion));
      await tester.pumpAndSettle();
      expect(find.text(Ar.installAnyway), findsOneWidget);
      expect(
        channel.downloads,
        0,
        reason: 'opening the door is not an install approval',
      );
    },
  );
  test(
    'cancelling during download leaves the offer and never launches setup',
    () async {
      final tmp = Directory.systemTemp.createTempSync('gempire-cancel-ui');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final channel = _StagedTransport();
      final app = AppState()..updatesEnabled = true;
      addTearDown(app.dispose);
      var launched = false;
      app.updater = Updater(
        currentVersion: '1.3.137+3',
        transport: channel,
        rolledBackFile: () async =>
            File('${tmp.path}/rolled-back-versions.txt'),
        updatesDirectory: () async => tmp,
        launch: (_, _) async {
          launched = true;
        },
      );
      await app.checkForUpdates();
      final downloading = app.takeUpdate();
      while (channel.downloads == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      app.cancelUpdateDownload();
      await downloading;
      expect(launched, isFalse);
      expect(app.updateError, isNull);
      expect(app.update, isNotNull);
      expect(app.updateInstalling, isFalse);
      expect(tmp.listSync(), isEmpty);
    },
  );
}
