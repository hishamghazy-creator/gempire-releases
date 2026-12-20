/// The card's files, rendered for real: the tiles the card now draws and the
/// gallery behind them. A golden is a picture of the widget tree the desktop
/// build draws, not of a Windows window; the fonts are the app's own.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/design/desktop_tokens.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/screens/board_card.dart';
import 'package:gempire_desktop/src/screens/post_files.dart';
import 'package:gempire_desktop/src/theme.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// A picture to stand in for a photograph of the work: two bands and a circle,
/// so the golden shows a real image being fitted into the tile.
Future<Uint8List> _picture(Color a, Color b) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const size = Size(300, 300);
  canvas.drawRect(Offset.zero & size, Paint()..color = a);
  canvas.drawRect(const Rect.fromLTWH(0, 190, 300, 110), Paint()..color = b);
  canvas.drawCircle(const Offset(150, 120), 62, Paint()..color = Colors.white.withValues(alpha: .55));
  final image = await recorder.endRecording().toImage(300, 300);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Widget _shell(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: home,
    );

const _files = [
  PostFile(fileId: 'f1', filename: 'EZZ 6 - carousel 1.png', contentType: 'image/png', stageInstanceId: 1046),
  PostFile(fileId: 'f2', filename: 'EZZ 6 - carousel 2.png', contentType: 'image/png', stageInstanceId: 1046),
  PostFile(fileId: 'f3', filename: 'EZZ 6 - carousel 3.png', contentType: 'image/png', stageInstanceId: 1046),
  PostFile(fileId: 'f4', filename: 'miran 12_17_.mp4', contentType: 'video/mp4', stageInstanceId: 1046),
  PostFile(fileId: 'f5', filename: 'brief.pdf', contentType: 'application/pdf', stageInstanceId: 1046),
];

void main() {
  late PostFileAccess access;

  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    final one = await _picture(const Color(0xFFF2C14E), const Color(0xFFB5651D));
    final two = await _picture(const Color(0xFF3E7CB1), const Color(0xFF1B2A41));
    final three = await _picture(const Color(0xFF6A994E), const Color(0xFF22301A));
    final images = {
      'f1': MemoryImage(one),
      'f2': MemoryImage(two),
      'f3': MemoryImage(three),
    };
    access = PostFileAccess(
      url: (id) => 'https://example.invalid/files/$id/download',
      headers: const {},
      save: (id, name) async => null,
      image: (f) => images[f.fileId] ?? const AssetImage('assets/web_icons/app.svg'),
    );
  });

  testWidgets('the card carries its files as tiles', (tester) async {
    tester.view.physicalSize = const Size(380, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(_shell(Scaffold(
      backgroundColor: DesktopTokens.canvas,
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: ProductionBoardCard(
          task: const BoardPost(postId: 394, title: 'black', status: 'In Progress'),
          details: const BoardCardDetails(
            projectLabel: 'Black Stone',
            statusLabel: 'اتنقل ومفيش مسؤول',
            monthLabel: 'ديسمبر 2026',
            assignment: BoardAssignment('ابراهيم الجوهرى', stageLabel: 'تصميم'),
            signal: BoardCardSignal.warning,
          ),
          projectLabel: 'Black Stone',
          ar: true,
          isContent: false,
          files: _files,
          fileAccess: access,
        ),
      ),
    )));
      await tester.pumpAndSettle();
      // A picture has to be decoded by the real engine before a golden can show
      // it; the fake clock of a widget test never gets there on its own.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    });

    // Open the card so the files are on screen, the way a person opens it.
    await tester.tap(find.byKey(const ValueKey('board-expand-394')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pumpAndSettle();

    await expectLater(find.byType(ProductionBoardCard), matchesGoldenFile('goldens/board_card_files.png'));
  });

  testWidgets('the gallery counts its way to the third of five', (tester) async {
    tester.view.physicalSize = const Size(1100, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_shell(Scaffold(
      backgroundColor: DesktopTokens.canvas,
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => showDialog<void>(
              context: context,
              barrierColor: Colors.black.withValues(alpha: .72),
              builder: (_) => PostFilesGallery(files: _files, access: access, ar: true, start: 2),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pumpAndSettle();

    expect(find.text('3 / 5'), findsOneWidget);
    await expectLater(find.byType(PostFilesGallery), matchesGoldenFile('goldens/board_gallery_third_of_five.png'));
  });
}
