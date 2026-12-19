// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

/// Frames of the two project screens, rendered on this machine so the round's
/// reviewer can look at them.
///
/// They are plain PNGs, not shared goldens: run
/// `flutter test test/project_frames.dart --update-goldens` to write them into
/// `test/frames/`, and nothing asserts against them. The file is deliberately
/// not named `*_test.dart`, so the suite does not run it: a picture rendered on
/// one machine cannot be a golden on another.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/projects/project_page.dart';
import 'package:gempire_desktop/src/screens/projects/projects_list_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

/// The same answers the page test uses, kept here so the frames need nothing
/// private from another file.
class _ProjectApi extends PageApi {
  _ProjectApi({required this.answers}) : super.fake(const ApiResult.ok(null));
  final Map<String, ApiResult> answers;
  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => answers[path] ?? const ApiResult.ok({'items': []});
}

const _projects = {
  'items': [
    {
      'project_id': 25,
      'name': 'THE BUN',
      'status': 'Active',
      'client_id': 19,
      'client_name': 'احمد متولى - محمد عز',
      'account_manager_user_id': 21,
    },
    {
      'project_id': 26,
      'name': 'كريب كامبانى',
      'status': 'Active',
      'client_id': 20,
      'client_name': 'احمد شلبى - كريم وليد',
      'account_manager_user_id': 20,
    },
    {
      'project_id': 29,
      'name': 'KEMI',
      'status': 'Active',
      'client_id': 22,
      'client_name': 'محمود ابو قطه',
      'account_manager_user_id': 21,
    },
  ],
  'page': 1,
  'page_size': 100,
  'total': 3,
};

const _tasks = [
  {
    'task_id': 366,
    'project_id': 25,
    'title': 'كونتنت -- TEST',
    'status': 'Closed & Published',
    'created_at': '2026-12-08T22:05:07',
    'due_date': null,
  },
  {
    'task_id': 370,
    'project_id': 25,
    'title': 'كونتنت -- TEST',
    'status': 'In Progress',
    'created_at': '2026-12-08T22:08:00',
    'due_date': '2026-12-20T00:00:00',
  },
  {
    'task_id': 500,
    'project_id': 26,
    'title': 'كونتنت -- Hhhh',
    'status': 'In Progress',
    'created_at': '2026-12-09T09:00:00',
    'due_date': null,
  },
  {
    'task_id': 501,
    'project_id': 29,
    'title': 'كونتنت -- ىىى',
    'status': 'In Progress',
    'created_at': '2026-12-10T09:00:00',
    'due_date': null,
  },
];

const _project = {
  'project_id': 25,
  'name': 'THE BUN',
  'status': 'Active',
  'client_id': 19,
  'client_name': 'احمد متولى - محمد عز',
  'account_manager_user_id': 21,
};

const _plans = {
  'items': [
    {
      'plan_id': 76,
      'period_year': 2026,
      'period_month': 12,
      'status': 'draft',
    },
  ],
};

const _workflows = [
  {'workflow_instance_id': 353, 'status': 'In Progress', 'title': 'TEST', 'monthly_plan_id': 76},
  {'workflow_instance_id': 355, 'status': 'Cancelled', 'title': 'mm', 'monthly_plan_id': 76},
];

const _audit = {
  'items': [
    {
      'occurred_at': '2026-12-17T13:55:16',
      'action': 'workflow_updated',
      'actor_user_id': 1,
    },
    {
      'occurred_at': '2026-12-16T13:54:32',
      'action': 'task_file_uploaded',
      'actor_user_id': 4,
    },
  ],
};

_ProjectApi _listApi() => _ProjectApi(
  answers: {
    '/internal/projects': const ApiResult.ok(_projects),
    '/internal/tasks/by-project-ids': const ApiResult.ok(_tasks),
  },
);

_ProjectApi _oneProjectApi() => _ProjectApi(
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

Widget _frame(Widget body, {bool arabic = true}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: Locale(arabic ? 'ar' : 'en'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: arabic),
  home: Scaffold(backgroundColor: const Color(0xFF080809), body: body),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// The program's own fonts, so the frame shows the Arabic it shows on screen
/// rather than the harness's empty boxes.
Future<void> _loadFonts() async {
  final cairo = FontLoader('Cairo')
    ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
  await cairo.load();
  for (final weight in [
    'Regular',
    'Semibold',
    'Bold',
    'Extrabold',
    'Black',
  ]) {
    final loader = FontLoader('Segoe UI')
      ..addFont(
        rootBundle.load(
          'assets/fonts/ProximaNova-$weight.otf',
        ),
      );
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('frame: the projects list', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_frame(ProjectsListPage(api: _listApi())));
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('frames/projects_list_ar.png'),
    );
  });

  testWidgets('frame: one project', (tester) async {
    tester.view.physicalSize = const Size(1440, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _frame(ProjectPage(api: _oneProjectApi(), projectId: 25)),
    );
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('frames/project_page_ar.png'),
    );
  });
}
