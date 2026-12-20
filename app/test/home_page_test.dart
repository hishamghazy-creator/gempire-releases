// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

/// The Home page's own words.
///
/// The page draws thirteen cards, and this test asks for each of them by the
/// words the web prints for it. It runs against an offline session, which is a
/// state the page has to draw anyway: every card stays, and each one says what
/// it has instead of disappearing.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/home/company_today_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

Future<void> _pump(WidgetTester tester, PageApi api, AppState app) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: DesktopTheme.dark(arabic: true),
      home: Scaffold(
        body: CompanyTodayPage(
          app: app,
          api: api,
          onOpen: (_) {},
          now: () => DateTime(2026, 12, 19, 21, 15),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('the thirteen cards are all drawn, in the web\'s words', (
    tester,
  ) async {
    final app = AppState()..seed(userName: 'HISHAM GHAZY');
    await _pump(tester, PageApi.fake(const ApiResult.offline()), app);

    for (final word in <String>[
      // 1 quick access
      'اختصاراتك',
      'الوصول السريع',
      'تخصيص',
      'نظرة عامة',
      'عملي',
      'المشاريع',
      'كارت الموظف',
      'إضافة',
      // 2 the punch
      'بصمة الحضور',
      'الحضور:',
      '--',
      'تسجيل حضور',
      'افتح بصمة الحضور',
      // 3 the merged My Work tiles
      'نشط',
      'متأخرة',
      'مستحق اليوم',
      'الاعتمادات',
      // 4 and 5 the two board tiles
      'ورك ستيشن',
      'كل بوست في مرحلته، افتح البورد',
      'الشركة النهارده',
      'مين حاضر، وإيه المستني منك، وإيه اللي واقف',
      // 6 next up
      'القادم',
      'شوف الكل',
      // 7 who is online
      'أونلاين دلوقتي (0)',
      'تفاصيل الحضور',
      // 8 the activity table
      'كل اللي سجّله النظام (0)',
      'علّم الكل كمقروء',
      'شغّل تنبيهات الموبايل',
      // 9 the company totals and the three charts
      'العمليات في نظرة',
      'العملاء النشطون',
      'المشاريع النشطة',
      'فتح المهام',
      'العمل المكتمل',
      'مسار العمل',
      'مسار النشر',
      'المشاريع حسب الحالة',
      // 10 what needs you
      'يحتاجك',
      'إجراء قيد الانتظار',
      'سجل اعتمادات المهام',
      // 11 and 12
      'الاتصال',
      'السجلات المخزَّنة مؤقتًا، كل النطاقات',
      // 13 the exceptions
      'الاستثناءات',
      'ما يحتاج إلى قرار',
    ]) {
      expect(find.text(word), findsOneWidget, reason: 'missing "$word"');
    }

    // The heading the page opens with.
    expect(find.textContaining('مساء الخير، HISHAM GHAZY'), findsOneWidget);
    expect(find.text('الإشارة لا الضجيج.'), findsOneWidget);
    expect(find.text('السبت 19 ديسمبر'), findsOneWidget);
    // The punch label stays a dash until today's record has actually arrived:
    // a page that says "not punched yet" from a read that never came back is
    // the claim this round removed.
    expect(find.text('البصمة متسجلتش'), findsNothing);
    app.dispose();
  });

  testWidgets('a card with nothing to show says why, and not that the company '
      'has nothing', (tester) async {
    final app = AppState()..seed(userName: 'HISHAM GHAZY');
    await _pump(tester, PageApi.fake(const ApiResult.offline()), app);

    // With no line these three cards were never asked, so none of them may
    // report an answer. The sentences name the missing connection instead of
    // "no exceptions", "nothing due" and "nobody online".
    expect(
      find.text('لا توجد استثناءات. كل ما يعرفه النظام يسير بشكل طبيعي.'),
      findsNothing,
    );
    expect(find.text('مفيش مهام مستحقة عليك دلوقتي.'), findsNothing);
    expect(find.text('مفيش حد ظاهر دلوقتي.'), findsNothing);
    expect(
      find.textContaining('مفيش مهام محفوظة على الجهاز لسه'),
      findsOneWidget,
    );
    expect(find.textContaining('مش معروف مين أونلاين'), findsOneWidget);
    expect(
      find.textContaining('الاستثناءات بتتحسب على السيرفر'),
      findsOneWidget,
    );
    app.dispose();
  });

  _chartTests();
}

/// A transport that answers each path from a fixture, so a test can hand the
/// page the same payloads the server sends.
class _Scripted implements ApiTransport {
  _Scripted(this.routes);
  final Map<String, Object?> routes;

  @override
  Future<ApiResult> send(ApiRequest request) async {
    final body = routes[request.path];
    return body == null
        ? const ApiResult.ok(<dynamic>[])
        : ApiResult.ok(body);
  }
}

void _chartTests() {
  testWidgets('the three charts come out as the web\'s own bars', (
    tester,
  ) async {
    // The payload below is the shape the live server sends, with the counts it
    // carried on 19 Dec 2026: 36 tasks whose stage states split 0/13/2/17/4,
    // and 43 workflows of which 16 are In Progress but only 15 belong to a
    // monthly plan - the one the web leaves out of the publishing path.
    final tasks = <Map<String, Object?>>[
      for (var i = 0; i < 17; i++)
        {'task_id': 400 + i, 'title': 't', 'status': 'In Progress', 'performer_user_id': 20, 'due_date': null},
      for (var i = 0; i < 10; i++)
        {'task_id': 500 + i, 'title': 't', 'status': 'Task', 'performer_user_id': 21, 'due_date': null},
      for (var i = 0; i < 3; i++)
        {'task_id': 600 + i, 'title': 't', 'status': 'Modification Required', 'performer_user_id': 22, 'due_date': null},
      for (var i = 0; i < 2; i++)
        {'task_id': 700 + i, 'title': 't', 'status': 'Task Under Review', 'performer_user_id': 23, 'due_date': null},
      for (var i = 0; i < 4; i++)
        {'task_id': 800 + i, 'title': 't', 'status': 'Closed & Published', 'performer_user_id': 24, 'due_date': null},
    ];
    final workStates = <Map<String, Object?>>[
      for (var i = 0; i < 17; i++) {'stage_status': 'Approved'},
      for (var i = 0; i < 10; i++) {'stage_status': 'Assigned'},
      for (var i = 0; i < 3; i++) {'stage_status': 'Revision Required'},
      for (var i = 0; i < 2; i++) {'stage_status': 'Pending Review'},
      for (var i = 0; i < 4; i++) {'stage_status': 'Completed'},
    ];
    final workflows = <Map<String, Object?>>[
      for (var i = 0; i < 15; i++)
        {'status': 'In Progress', 'is_purged': false, 'monthly_plan_id': 80},
      // The orphan: In Progress, no monthly plan.
      {'status': 'In Progress', 'is_purged': false, 'monthly_plan_id': null},
      {'status': 'Completed', 'is_purged': false, 'monthly_plan_id': 76},
      for (var i = 0; i < 24; i++)
        {'status': 'Cancelled', 'is_purged': true, 'monthly_plan_id': 80},
      for (var i = 0; i < 2; i++)
        {'status': 'Draft', 'is_purged': false, 'monthly_plan_id': 80},
    ];
    final app = AppState()..seed(userName: 'HISHAM GHAZY');
    final api = PageApi(
      app: app,
      transport: _Scripted(<String, Object?>{
        '/internal/tasks': {'items': tasks, 'total': 36},
        '/internal/projects': {
          'items': [
            for (var i = 0; i < 12; i++)
              {'project_id': 25 + i, 'name': 'p', 'status': 'Active'},
          ],
          'total': 12,
        },
        '/internal/clients': {'items': <Object?>[], 'total': 18},
        '/task-work-states': workStates,
        '/projects/workflows/by-ids': workflows,
      }),
    );
    await _pump(tester, api, app);

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .toList();

    final workflow = texts.indexOf('مسار العمل');
    expect(workflow, isNonNegative);
    expect(texts.sublist(workflow + 1, workflow + 11), <String>[
      'جديدة / مُسندة', '0',
      'قيد التنفيذ', '13',
      'قيد المراجعة', '2',
      'معتمد', '17',
      'منشورة', '4',
    ]);

    final publishing = texts.indexOf('مسار النشر');
    expect(publishing, isNonNegative);
    expect(texts.sublist(publishing + 1, publishing + 9), <String>[
      'قيد التنفيذ', '15',
      'جاهز للنشر', '0',
      'محطة النشر', '0',
      'منشورة', '1',
    ]);

    // The headline totals over the same payload.
    expect(find.text('الإجمالي 18'), findsOneWidget);
    expect(find.text('الإجمالي 12'), findsOneWidget);
    app.dispose();
  });
}
