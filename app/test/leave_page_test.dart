/// The leave page: the balance is the reason it exists, and it must never be a
/// number this client worked out for itself.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/leave_balance.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/leave_page.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';

/// Answers per path, because this page makes two reads and they carry different
/// facts. A single canned answer would let the earned-days read pass by
/// accident.
class _ByPath implements ApiTransport {
  _ByPath(this.answers);
  final Map<String, ApiResult> answers;
  final List<String> asked = [];

  @override
  Future<ApiResult> send(ApiRequest request) async {
    asked.add(request.path);
    return answers[request.path] ?? const ApiResult.notFound();
  }
}

Map<String, dynamic> _profile({
  int remaining = 9,
  int allowance = 15,
  int used = 3,
  bool probation = false,
  String? probationEnd,
}) =>
    {
      'user_id': 1,
      'hire_date': '2025-01-01',
      'leave_remaining': remaining,
      'leave_allowance': allowance,
      'leave_used': used,
      'leave_year_start': '2026-11-14',
      'leave_year_end': '2027-11-13',
      'in_probation': probation,
      'probation_end': probationEnd,
    };

Map<String, dynamic> _comp(int remaining) => {'user_id': 1, 'earned': 3, 'used': 1, 'remaining': remaining};

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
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
      home: Scaffold(backgroundColor: ErpTheme.bg, body: home),
    );

/// The page shows a spinner until the read lands, and a spinner never settles,
/// so pumpAndSettle would wait for a stillness that cannot come. Pump frames.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => uiLanguage = () => true);
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('the number is the server\'s, never entitled minus used', (tester) async {
    final app = AppState();
    app.seed(userName: 'نور', online: true);
    addTearDown(app.dispose);

    // 15 allowance, 3 used, but the server says 9 remaining. A client that
    // subtracted would print 12 here and be confidently wrong.
    final transport = _ByPath({
      '/hr/profiles/1': ApiResult.ok(_profile(remaining: 9, allowance: 15, used: 3)),
      '/hr/comp-days/balance': ApiResult.ok(_comp(4)),
    });

    await tester.pumpWidget(_shell(LeavePage(app: app, api: PageApi(app: app, transport: transport), now: () => DateTime(2026, 12, 17, 18, 40))));
    await _settle(tester);

    expect(find.text('9 / 15'), findsOneWidget);
    expect(find.text('12 / 15'), findsNothing);
    expect(find.textContaining(Ar.leaveEarnedLabel), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text(Ar.leaveNone), findsOneWidget);
  });

  testWidgets('the trial chip is drawn from in_probation, not always', (tester) async {
    final app = AppState();
    app.seed(userName: 'نور', online: true);
    addTearDown(app.dispose);

    final onTrial = _ByPath({
      '/hr/profiles/1': ApiResult.ok(_profile(probation: true, probationEnd: '2027-02-14')),
      '/hr/comp-days/balance': ApiResult.ok(_comp(0)),
    });
    await tester.pumpWidget(_shell(LeavePage(app: app, api: PageApi(app: app, transport: onTrial))));
    await _settle(tester);
    expect(find.textContaining(Ar.leaveTrialChip), findsOneWidget);
    expect(find.text(Ar.leaveTrialRule), findsOneWidget);

    final notOnTrial = _ByPath({
      '/hr/profiles/1': ApiResult.ok(_profile()),
      '/hr/comp-days/balance': ApiResult.ok(_comp(0)),
    });
    await tester.pumpWidget(_shell(LeavePage(
      key: UniqueKey(),
      app: app,
      api: PageApi(app: app, transport: notOnTrial),
    )));
    await _settle(tester);
    expect(find.textContaining(Ar.leaveTrialChip), findsNothing);
    expect(find.text(Ar.leaveTrialRule), findsNothing);
  });

  testWidgets('no line: the saved number is shown with the date it was read', (tester) async {
    final app = AppState();
    app.seed(userName: 'نور', online: false);
    addTearDown(app.dispose);

    final cache = MemoryLeaveBalanceStore(LeaveBalance(
      remaining: 11,
      allowance: 15,
      used: 4,
      yearStart: '2026-11-14',
      yearEnd: '2027-11-13',
      inProbation: false,
      probationEnd: null,
      earned: 2,
      fetchedAt: DateTime(2026, 12, 16, 9, 41),
    ));

    final offline = _ByPath({'/hr/profiles/1': const ApiResult.offline()});
    await tester.pumpWidget(_shell(LeavePage(app: app, api: PageApi(app: app, transport: offline), cache: cache)));
    await _settle(tester);

    // The saved number, the banner that says it is saved, and the date it came
    // from - never a stale number dressed as today's.
    expect(find.text('11 / 15'), findsOneWidget);
    expect(find.text(Ar.leaveBalanceSaved), findsOneWidget);
    expect(find.textContaining('16 ديسمبر 2026'), findsOneWidget);
    expect(find.textContaining('17 ديسمبر 2026'), findsNothing);
  });

  testWidgets('the page as it draws: balance first, then the record', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(userName: 'نور', online: true, lastSync: DateTime(2026, 12, 17, 9, 42));
    addTearDown(app.dispose);

    final transport = _ByPath({
      '/hr/profiles/1': ApiResult.ok(_profile(remaining: 15, allowance: 15, used: 0, probation: true, probationEnd: '2027-02-14')),
      '/hr/comp-days/balance': ApiResult.ok(_comp(0)),
    });

    await tester.pumpWidget(_shell(LeavePage(
      app: app,
      api: PageApi(app: app, transport: transport),
      now: () => DateTime(2026, 12, 17, 18, 40),
    )));
    await _settle(tester);

    expect(find.textContaining(Ar.leaveBalanceLabel), findsOneWidget);
    // The web draws no request form and no "طلباتي" heading on this route, so
    // the desktop does not either: what is left is the balance and the record.
    expect(find.text(Ar.sendLeaveRequest), findsNothing);
    expect(find.text('طلباتي'), findsNothing);
    expect(find.text(Ar.leaveNone), findsOneWidget);
    await expectLater(find.byType(LeavePage), matchesGoldenFile('goldens/leave_page.png'));
  });
}
