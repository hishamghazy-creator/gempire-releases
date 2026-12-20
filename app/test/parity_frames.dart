// Keep the same Material import as the application dependency.
// ignore_for_file: deprecated_member_use

/// Frames of the pages this round changed, rendered on this machine beside the
/// live web page they stand for.
///
/// Not a golden comparison and deliberately not named `*_test.dart`: run it with
///
///   flutter test test/parity_frames.dart
///
/// and each frame is written to `/tmp/frames/<name>.png`. The fixtures are the
/// shapes the server sends, not the company's rows.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/workspace_chrome.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

const frameKey = ValueKey('parity-frame');

class _PathApi extends PageApi {
  _PathApi(this.byPath) : super.fake(const ApiResult.ok({'items': []}));

  final Map<String, ApiResult> byPath;

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => byPath[path] ?? const ApiResult.ok({
    'items': <Object?>[],
    'page': 1,
    'page_size': 100,
    'total': 0,
  });

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async => const ApiResult.ok(null);
}

Widget shellApp(AppState app, String route) => RepaintBoundary(
  key: frameKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: workspaceTheme(true),
    home: Scaffold(
      body: AnimatedBuilder(
        animation: app,
        builder: (_, _) => DesktopWorkspace(app: app, initialRoute: route),
      ),
    ),
  ),
);

Future<void> write(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(frameKey),
    );
    final image = await boundary.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    Directory('/tmp/frames').createSync(recursive: true);
    File('/tmp/frames/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

AppState ownerApp(PageApi api) => AppState()
  ..seed(
    userName: 'HISHAM GHAZY',
    online: true,
    lastSync: DateTime(2026, 12, 20, 2, 41),
  )
  ..navRail = NavRail.tryFromCurrentJson(payload('owner'))!
  ..pageApi = api
  ..account = {'user_id': 1, 'name': 'HISHAM GHAZY', 'email': 'admin@example.local'};

ApiResult page(List<Map<String, Object?>> items) => ApiResult.ok({
  'items': items,
  'page': 1,
  'page_size': 100,
  'total': items.length,
});

final _tasks = page([
  {
    'task_id': 372,
    'title': 'مراجعة -- TEST',
    'status': 'In Progress',
    'performer_user_id': 1,
    'due_date': null,
  },
]);

final _clients = page([
  {
    'client_id': 19,
    'name': 'احمد متولى - محمد عز',
    'classification_tier_id': null,
    'onboarding_status': 'Active',
    'status': 'Active',
    'is_archived': false,
  },
  {
    'client_id': 20,
    'name': 'احمد شلبى - كريم وليد',
    'classification_tier_id': null,
    'onboarding_status': 'Active',
    'status': 'Active',
    'is_archived': false,
  },
]);

final _projects = page([
  {
    'project_id': 25,
    'name': 'THE BUN',
    'status': 'Active',
    'client_id': 19,
    'client_name': 'احمد متولى - محمد عز',
    'account_manager_user_id': null,
  },
  {
    'project_id': 26,
    'name': 'كريب كامبانى',
    'status': 'Active',
    'client_id': 20,
    'client_name': 'احمد شلبى - كريم وليد',
    'account_manager_user_id': null,
  },
]);

final _team = page([
  {
    'user_id': 1,
    'name': 'HISHAM GHAZY',
    'department': 'MANAGMENT TEAM',
    'metrics': <Object?>[],
    'assigned': 2,
    'approved': 1,
    'on_time': 1,
    'late_open': 0,
    'revisions': 0,
    'avg_score': null,
    'on_time_pct': 100,
    'avg_delay_days': null,
    'active': 1,
  },
]);

/// The app's own Cairo, so Arabic draws as Arabic and not as boxes.
Future<void> loadFonts() async {
  await (FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf')))
      .load();
  final sdk = Platform.environment['FLUTTER_ROOT'];
  if (sdk == null) return;
  final material = File(
    '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (material.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(
            Future.value(ByteData.sublistView(material.readAsBytesSync())),
          ))
        .load();
  }
}

void main() {
  setUpAll(loadFonts);
  final api = _PathApi({
    '/internal/tasks': _tasks,
    '/internal/presence/now': page([
      {'user_id': 1, 'name': 'HISHAM GHAZY', 'online': true},
      {
        'user_id': 2,
        'name': 'حسن ابو النور',
        'online': false,
        'last_login_at': '2026-12-19T14:54:00Z',
      },
    ]),
    '/owner-feed': ApiResult.ok({
      'items': [
        {
          'created_at': '2026-12-19T21:43:00Z',
          'action': 'backup_restore_validated',
          'actor_name': 'HISHAM GHAZY',
        },
        {
          'created_at': '2026-12-19T21:00:00Z',
          'action': 'backup_run_completed',
          'actor_name': 'النظام',
        },
      ],
      'unseen_count': 479,
    }),
    '/task-approvals/actionable': page([]),
    '/task-approvals': ApiResult.ok({'items': <Object?>[], 'total': 2}),
    '/attendance/today': const ApiResult.ok(null),
    '/internal/clients': _clients,
    '/internal/projects': _projects,
    '/assignment-exceptions': page([]),
    '/internal/employees': page([
      {'user_id': 1, 'name': 'HISHAM GHAZY'},
      {'user_id': 2, 'name': 'حسن ابو النور'},
    ]),
    '/internal/clients/classification-tiers': page([]),
    '/internal/services': page([]),
    '/service-lines': page([]),
    '/internal/sleep-screen': ApiResult.ok({'animation_code': 'stars'}),
    '/internal/employees/1/sessions': page([]),
    '/communications/policies/effective/current': ApiResult.ok({'values': {}}),
    '/sla-definitions': page([]),
    '/reports': page([]),
    '/kpis': page([]),
    '/kpi/employees': ApiResult.ok(<Map<String, dynamic>>[
      {
        'user_id': 1,
        'name': 'HISHAM GHAZY',
        'department_name': 'MANAGMENT TEAM',
        'metrics': <Object?>[],
        'assigned': 2,
        'approved': 1,
        'on_time': 1,
        'late_open': 0,
        'revisions': 0,
        'avg_score': null,
        'on_time_pct': 100,
        'avg_delay_days': null,
        'active': 1,
      },
      {
        'user_id': 2,
        'name': 'حسن ابو النور',
        'department_name': 'DESIGN TEAM',
        'metrics': <Object?>[],
        'assigned': 3,
        'approved': 1,
        'on_time': 1,
        'late_open': 0,
        'revisions': 0,
        'avg_score': null,
        'on_time_pct': 100,
        'avg_delay_days': null,
        'active': 2,
      },
    ]),
    '/kpi/metrics': ApiResult.ok(<Map<String, dynamic>>[
      {
        'metric_id': 1,
        'code': 'assigned',
        'label': 'المسند',
        'unit': null,
        'visible': true,
      },
      {
        'metric_id': 2,
        'code': 'approved',
        'label': 'معتمد',
        'unit': null,
        'visible': true,
      },
      {
        'metric_id': 3,
        'code': 'on_time',
        'label': 'في الوقت المحدد',
        'unit': null,
        'visible': true,
      },
    ]),
    '/hr/profiles/1': ApiResult.ok({
      'user_id': 1,
      'name': 'HISHAM GHAZY',
      'hire_date': '2024-01-01',
      'annual_leave_days': 21,
    }),
    '/hr/comp-days/balance': ApiResult.ok({'earned': 0, 'used': 0}),
    // The live route answers with a bare array of rows, not an envelope - read
    // off GET /api/hr/leave as the web itself calls it.
    '/hr/leave': ApiResult.ok(<Map<String, dynamic>>[
      {
        'leave_id': 4,
        'user_id': 1,
        'start_date': '2026-12-20',
        'end_date': '2026-12-20',
        'days': 1,
        'status': 'cancelled',
        'kind': 'annual',
        'is_paid': true,
        'requested_at': '2026-12-07T15:05:00Z',
        'decision_note': null,
      },
      {
        'leave_id': 4,
        'user_id': 1,
        'start_date': '2026-12-08',
        'end_date': '2026-12-20',
        'days': 11,
        'status': 'cancelled',
        'kind': 'annual',
        'is_paid': true,
        'requested_at': '2026-12-07T15:06:00Z',
        'decision_note': null,
      },
    ]),
  });

  const routes = <String, String>{
    'my-day': '/my-day',
    'home': '/',
    'projects': '/projects',
    'clients': '/clients',
    'clients-form': '/clients',
    'settings': '/settings',
    'sla': '/sla',
    'reports': '/reports',
    'kpi': '/kpi',
    'performance-overview': '/performance/overview',
    'leave': '/leave',
  };

  for (final entry in routes.entries) {
    testWidgets('frame ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final app = ownerApp(api);
      await tester.pumpWidget(shellApp(app, entry.value));
      await tester.pumpAndSettle(const Duration(milliseconds: 60));
      // The two pages whose change is a panel: open it, so the frame shows what
      // was added rather than the page it sits on.
      if (entry.key == 'projects') {
        await tester.tap(find.text('+ إضافة مشروع').last);
        await tester.pump(const Duration(milliseconds: 80));
      }
      if (entry.key == 'clients-form') {
        await tester.tap(find.textContaining('إضافة عميل').last);
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.pumpAndSettle(const Duration(milliseconds: 60));
      await write(tester, entry.key);
      app.dispose();
      await tester.pumpWidget(const SizedBox());
    });
  }
}
