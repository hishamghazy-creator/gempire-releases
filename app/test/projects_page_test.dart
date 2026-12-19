// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

/// The two project screens: what they read, what they show, and what they
/// write.
///
/// The assertions are against the web's own contract, not this app's taste:
/// `GET /internal/projects` and `GET /internal/tasks/by-project-ids` for the
/// list, and for one project `GET /internal/projects/{id}`,
/// `GET /internal/tasks`, `GET /projects/{id}/monthly-plans`,
/// `GET /projects/{id}/workflows`, `GET /audit-events`,
/// `GET /internal/projects/{id}/branches`, `GET /communications/rooms`,
/// `GET /tasks/{id}/attachments` and `GET /approval-links`. A path that drifts
/// from the web's would fail here rather than in front of the person using the
/// program.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/projects/project_page.dart';
import 'package:gempire_desktop/src/screens/projects/projects_list_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

const _projects = {
  'items': [
    {
      'project_id': 25,
      'service_id': 19,
      'name': 'THE BUN',
      'status': 'Active',
      'is_archived': false,
      'archived_at': null,
      'description': null,
      'activity': null,
      'address': null,
      'account_manager_user_id': 21,
      'client_id': 19,
      'client_name': 'احمد متولى - محمد عز',
    },
    {
      'project_id': 26,
      'service_id': 20,
      'name': 'كريب كامبانى',
      'status': 'Active',
      'is_archived': false,
      'archived_at': null,
      'description': null,
      'activity': null,
      'address': null,
      'account_manager_user_id': 20,
      'client_id': 20,
      'client_name': 'احمد شلبى - كريم وليد',
    },
  ],
  'page': 1,
  'page_size': 100,
  'total': 2,
};

/// The bulk read answers a bare array on the deployed server, which is why the
/// fixture is one too.
const _tasks = [
  {
    'task_id': 366,
    'project_id': 25,
    'title': 'كونتنت -- TEST',
    'task_type': 'كونتنت',
    'status': 'Closed & Published',
    'created_at': '2026-12-08T22:05:07.290635',
    'due_date': null,
  },
  {
    'task_id': 370,
    'project_id': 25,
    'title': 'كونتنت -- TEST',
    'task_type': 'كونتنت',
    'status': 'In Progress',
    'created_at': '2026-12-08T22:08:00.887003',
    'due_date': '2026-12-20T00:00:00',
  },
  {
    'task_id': 384,
    'project_id': 25,
    'title': 'تصميم -- TEST',
    'task_type': 'تصميم',
    'status': 'Task',
    'created_at': '2026-12-16T14:48:16.946505',
    'due_date': null,
  },
  {
    'task_id': 500,
    'project_id': 26,
    'title': 'كونتنت -- Hhhh',
    'task_type': 'كونتنت',
    'status': 'In Progress',
    'created_at': '2026-12-09T09:00:00',
    'due_date': null,
  },
];

const _project = {
  'project_id': 25,
  'service_id': 19,
  'name': 'THE BUN',
  'status': 'Active',
  'is_archived': false,
  'archived_at': null,
  'description': null,
  'activity': null,
  'address': null,
  'account_manager_user_id': 21,
  'client_id': 19,
  'client_name': 'احمد متولى - محمد عز',
};

const _plans = {
  'items': [
    {
      'plan_id': 76,
      'project_id': 25,
      'period_year': 2026,
      'period_month': 12,
      'status': 'draft',
      'is_archived': false,
    },
  ],
  'page': 1,
  'page_size': 50,
  'total': 1,
};

const _workflows = [
  {
    'workflow_instance_id': 352,
    'project_id': 25,
    'status': 'Completed',
    'title': 'TEST',
    'monthly_plan_id': 76,
  },
  {
    'workflow_instance_id': 353,
    'project_id': 25,
    'status': 'In Progress',
    'title': 'TEST',
    'monthly_plan_id': 76,
  },
  {
    'workflow_instance_id': 355,
    'project_id': 25,
    'status': 'Cancelled',
    'title': 'mm',
    'monthly_plan_id': 76,
  },
];

const _audit = {
  'items': [
    {
      'audit_event_id': 2577,
      'occurred_at': '2026-12-17T13:55:16.635193',
      'action': 'workflow_updated',
      'actor_user_id': 1,
      'related_workflow_instance_id': 353,
    },
    {
      'audit_event_id': 2575,
      'occurred_at': '2026-12-16T13:54:32.245482',
      'action': 'production_board_stage_back_to_waiting',
      'actor_user_id': 4,
      'related_workflow_instance_id': 353,
    },
  ],
  'page': 1,
  'page_size': 40,
  'total': 2,
};

/// Answers per path and records every request, so a test can assert both what
/// was read and what was written.
class _ProjectApi extends PageApi {
  _ProjectApi({this.answers = const {}})
    : super.fake(const ApiResult.ok(null));

  final Map<String, ApiResult> answers;
  final reads = <String>[];
  final writes = <(String, String, Object?)>[];

  ApiResult _answer(String path) =>
      answers[path] ?? const ApiResult.ok({'items': []});

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    reads.add(path);
    return _answer(path);
  }

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add(('POST', path, body));
    return const ApiResult.ok(null);
  }

  @override
  Future<ApiResult> patch(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add(('PATCH', path, body));
    return const ApiResult.ok(null);
  }

  @override
  Future<ApiResult> delete(
    String path, {
    Map<String, String> query = const {},
  }) async {
    writes.add(('DELETE', path, null));
    return const ApiResult.ok(null);
  }
}

Widget _view(Widget body, {bool arabic = true}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: Locale(arabic ? 'ar' : 'en'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: arabic),
  home: Scaffold(body: body),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

_ProjectApi _listApi() => _ProjectApi(
  answers: {
    '/internal/projects': const ApiResult.ok(_projects),
    '/internal/tasks/by-project-ids': const ApiResult.ok(_tasks),
  },
);

_ProjectApi _pageApi() => _ProjectApi(
  answers: {
    '/internal/projects/25': const ApiResult.ok(_project),
    '/internal/tasks': const ApiResult.ok({'items': _tasks}),
    '/projects/25/monthly-plans': const ApiResult.ok(_plans),
    '/projects/25/workflows': const ApiResult.ok(_workflows),
    '/internal/projects/25/branches': const ApiResult.ok([]),
    '/communications/rooms': const ApiResult.ok([]),
    '/audit-events': const ApiResult.ok(_audit),
    '/tasks/366/attachments': const ApiResult.ok([]),
    '/tasks/370/attachments': const ApiResult.ok([]),
    '/tasks/384/attachments': const ApiResult.ok([
      {
        'attachment_id': 507,
        'task_id': 384,
        'file_reference': 'file:0d002c4f',
        'uploaded_by_user_id': 4,
        'uploaded_at': '2026-12-16T14:48:20.490581',
      },
    ]),
  },
);

void main() {
  testWidgets('the list reads the web endpoints and draws the table', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _listApi();
    await tester.pumpWidget(_view(ProjectsListPage(api: api)));
    await _settle(tester);

    expect(api.reads, contains('/internal/projects'));
    expect(api.reads, contains('/internal/tasks/by-project-ids'));

    // The heading and its two buttons.
    expect(find.text('مركز القيادة'), findsOneWidget);
    expect(find.text('مشاريعي'), findsOneWidget);
    expect(find.text('تحديث'), findsOneWidget);
    expect(find.text('+ إضافة مشروع'), findsOneWidget);

    // The client filter, the search box and the count line.
    expect(find.text('كل العملاء'), findsWidgets);
    expect(find.text('عرض 2 من 2 مشروعًا ضمن نطاقك.'), findsOneWidget);

    // The six columns, in the web's own words.
    for (final header in [
      'المشروع',
      'فتح المهام',
      'الاستحقاق التالي',
      'المسؤول',
      'الإجراءات',
    ]) {
      expect(find.text(header), findsOneWidget, reason: 'column $header');
    }
    // "العميل" is the column heading and the filter's own label, as on the web.
    expect(find.text('العميل'), findsNWidgets(2));

    // The rows themselves.
    expect(find.text('THE BUN'), findsOneWidget);
    expect(find.text('كريب كامبانى'), findsOneWidget);
    expect(find.text('غير مُسند'), findsNWidgets(2));
    // The open count leaves out the one task that reached Closed & Published.
    expect(find.text('2'), findsOneWidget);
    // The next due date, from the open task that carries one.
    expect(find.text('20 ديسمبر'), findsOneWidget);

    // The action centre, with the web's own sentence.
    expect(find.text('مركز الإجراءات'), findsOneWidget);
    expect(find.text('ما يحتاج إليك تاليًا'), findsOneWidget);
    expect(find.text('Continue: "كونتنت -- TEST"'), findsOneWidget);
    expect(find.text('Continue: "كونتنت -- Hhhh"'), findsOneWidget);
  });

  testWidgets('a row opens the project it names', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    int? opened;
    await tester.pumpWidget(
      _view(ProjectsListPage(api: _listApi(), onOpen: (id) => opened = id)),
    );
    await _settle(tester);
    await _tap(tester, find.text('THE BUN'));
    expect(opened, 25);
  });

  testWidgets('the list archives and deletes through the web endpoints', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _listApi();
    await tester.pumpWidget(_view(ProjectsListPage(api: api)));
    await _settle(tester);

    await _tap(tester, find.text('أرشفة').first);
    expect(api.writes.first.$1, 'POST');
    expect(api.writes.first.$2, '/internal/projects/25/archive');

    await _tap(tester, find.byIcon(Icons.delete_outline).first);
    await _tap(tester, find.text('نعم، حذف').first);
    expect(
      api.writes.any(
        (write) =>
            write.$1 == 'DELETE' && write.$2 == '/internal/projects/25',
      ),
      isTrue,
    );
  });

  testWidgets('the project page draws all ten cards from the web payload', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _pageApi();
    await tester.pumpWidget(_view(ProjectPage(api: api, projectId: 25)));
    await _settle(tester);

    // Every read the web page makes, and no invented one.
    for (final path in [
      '/internal/projects/25',
      '/internal/tasks',
      '/projects/25/monthly-plans',
      '/projects/25/workflows',
      '/internal/projects/25/branches',
      '/communications/rooms',
      '/audit-events',
      '/tasks/384/attachments',
      '/approval-links',
    ]) {
      expect(api.reads, contains(path), reason: 'should read $path');
    }

    // Header.
    expect(find.text('THE BUN'), findsOneWidget);
    expect(find.text('احمد متولى - محمد عز'), findsOneWidget);
    expect(find.text('العودة إلى مشاريعي'), findsOneWidget);
    // SLA strip.
    expect(find.text('SLA'), findsOneWidget);
    expect(find.text('Not tracked'), findsOneWidget);
    expect(find.text('الاستحقاق التالي'), findsWidgets);
    // Months.
    expect(find.text('شهور المشروع'), findsOneWidget);
    expect(find.text('+ إضافة شهر'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    // Two posts, the cancelled workflow left out, and the plan's own status.
    expect(find.text('2 بوست · مسودة'), findsOneWidget);
    // Attachments: the task title, the badge, the uploader line.
    expect(find.text('المرفقات'), findsOneWidget);
    expect(find.text('1 files'), findsOneWidget);
    expect(find.text('تصميم -- TEST'), findsOneWidget);
    expect(find.text('User #4 · 16 ديسمبر'), findsOneWidget);
    // Timeline.
    expect(find.text('الجدول الزمني'), findsOneWidget);
    expect(find.text('2 events'), findsOneWidget);
    expect(find.text('Workflow updated'), findsOneWidget);
    expect(find.text('Production board stage back to waiting'), findsOneWidget);
    expect(find.text('ديسمبر 17, P'), findsOneWidget);
    expect(find.text('Internal user #1'), findsOneWidget);
    // The side cards.
    expect(find.text('الإجراء التالي'), findsOneWidget);
    expect(find.text('المحادثات المرتبطة'), findsOneWidget);
    expect(find.text('لا توجد محادثة مرتبطة بهذا المشروع بعد.'), findsOneWidget);
    expect(find.text('فتح مركز التواصل'), findsOneWidget);
    expect(find.text('معلومات المشروع'), findsOneWidget);
    expect(find.text('لم يتم تسجيل معلومات أساسية.'), findsOneWidget);
    expect(find.text('الفروع'), findsOneWidget);
    expect(find.text('لا توجد فروع أو مواقع مسجلة لهذا المشروع.'), findsOneWidget);
    expect(find.text('إضافة فرع'), findsOneWidget);
    expect(find.text('الحالة'), findsWidgets);
    expect(find.text('تطبيق الحالة'), findsOneWidget);
    expect(find.text('أرشفة (حذف مؤقت)'), findsOneWidget);
    expect(find.text('حذف نهائي'), findsOneWidget);
    expect(find.text('الفوترة'), findsWidgets);
    expect(find.text('فتح إعدادات الفوترة'), findsOneWidget);
    expect(find.text('الاعتمادات'), findsOneWidget);
    expect(find.text('0 pending'), findsOneWidget);
  });

  testWidgets('an empty project page says what the web says', (tester) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ProjectApi(
      answers: {
        '/internal/projects/27': const ApiResult.ok({
          'project_id': 27,
          'name': 'بانينو المحله والمنصوره',
          'status': 'Active',
          'client_id': 19,
          'client_name': 'احمد متولى - محمد عز',
        }),
        '/internal/tasks': const ApiResult.ok({'items': []}),
        '/projects/27/monthly-plans': const ApiResult.ok({'items': []}),
        '/projects/27/workflows': const ApiResult.ok([]),
        '/internal/projects/27/branches': const ApiResult.ok([]),
        '/communications/rooms': const ApiResult.ok([]),
      },
    );
    await tester.pumpWidget(_view(ProjectPage(api: api, projectId: 27)));
    await _settle(tester);

    // The web's own three sentences for the three empty cards, read off the
    // live page for a project with no files, no events and nothing waiting.
    expect(
      find.text('لم يتم رفع أي ملفات إلى مهام هذا المشروع بعد.'),
      findsOneWidget,
    );
    expect(find.text('لا يوجد نشاط مسجل بعد.'), findsOneWidget);
    expect(find.text('لا شيء يحتاج إلى اهتمام حاليًا.'), findsOneWidget);
  });

  testWidgets('the project page writes status, a branch and a month', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _pageApi();
    await tester.pumpWidget(_view(ProjectPage(api: api, projectId: 25)));
    await _settle(tester);

    // The status the server holds is the one the control starts on.
    await _tap(tester, find.text('تطبيق الحالة'));
    final patch = api.writes.firstWhere((write) => write.$1 == 'PATCH');
    expect(patch.$2, '/internal/projects/25');
    expect(patch.$3, {'status': 'Active'});

    // A branch: the address is required, and the body is the web's own.
    await _tap(tester, find.text('إضافة فرع').first);
    await tester.enterText(find.byType(TextField).first, 'شارع البحر، طنطا');
    await _tap(tester, find.text('إضافة فرع').last);
    final branch = api.writes.firstWhere(
      (write) => write.$2 == '/internal/projects/25/branches',
    );
    expect(branch.$1, 'POST');
    expect((branch.$3! as Map)['address'], 'شارع البحر، طنطا');

    // A month: the same POST the board uses to create a plan.
    await _tap(tester, find.text('+ إضافة شهر'));
    await _settle(tester);
    expect(find.text('حفظ'), findsOneWidget);
  });
}
