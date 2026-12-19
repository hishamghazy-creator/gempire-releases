// The three cards the client page grew: service lines, attention, activity.
//
// These assert words and the bodies the page sends, not pixels. A frame of the
// same page is produced separately; what matters here is that the card says
// what the web says and that its controls reach the server.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/clients/client_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

/// Answers reads from a table and remembers every write, so a test can say
/// both what the screen shows and what the page sent.
class _RecordingApi extends PageApi {
  _RecordingApi(this.answers) : super.fake(const ApiResult.ok(null));

  final Map<String, ApiResult> answers;
  final List<({String method, String path, Object? body})> writes = [];

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => answers[path] ?? const ApiResult.ok({'items': []});

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add((method: 'POST', path: path, body: body));
    return const ApiResult.ok({'ok': true});
  }

  @override
  Future<ApiResult> patch(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add((method: 'PATCH', path: path, body: body));
    return const ApiResult.ok({'ok': true});
  }

  @override
  Future<ApiResult> delete(
    String path, {
    Map<String, String> query = const {},
  }) async {
    writes.add((method: 'DELETE', path: path, body: null));
    return const ApiResult.ok({'ok': true});
  }
}

const _client = {
  'client_id': 38,
  'name': 'شادي برايم',
  'classification_tier_id': 2,
  'onboarding_status': 'Active',
  'created_at': '2026-12-15T09:00:00',
  'status': 'Active',
  'is_archived': false,
};

const _services = {
  'items': [
    {'service_id': 31, 'client_id': 38, 'service_line_name': 'SOCIAL MEDIA'},
  ],
  'page': 1,
  'page_size': 50,
  'total': 1,
};

const _catalogue = [
  {'service_line_id': 2, 'name': 'BRANDING', 'status': 'active'},
  {'service_line_id': 3, 'name': 'Media production', 'status': 'active'},
  {'service_line_id': 1, 'name': 'SOCIAL MEDIA', 'status': 'active'},
];

const _projects = {
  'items': [
    {
      'project_id': 34,
      'service_id': 31,
      'name': 'prime print',
      'status': 'Active',
      'is_archived': false,
      'client_id': 38,
    },
    {
      'project_id': 35,
      'service_id': 31,
      'name': 'حملة الشتاء',
      'status': 'On Hold',
      'is_archived': false,
      'client_id': 38,
    },
  ],
};

const _workflows = [
  {'workflow_instance_id': 356, 'project_id': 34},
];

const _audit = {
  'items': [
    {
      'audit_event_id': 2259,
      'occurred_at': '2026-12-16T08:55:21',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'workflow_purged',
      'reason': 'Card deleted from the board',
    },
  ],
};

Map<String, ApiResult> _answers({bool withServices = true}) => {
  '/internal/clients/38': const ApiResult.ok(_client),
  '/internal/clients/38/contacts': const ApiResult.ok({'items': []}),
  '/internal/clients/classification-tiers': const ApiResult.ok([
    {'tier_id': 2, 'tier_name': 'Basic'},
  ]),
  '/internal/services': ApiResult.ok(
    withServices ? _services : const {'items': []},
  ),
  '/service-lines': const ApiResult.ok(_catalogue),
  '/internal/projects': const ApiResult.ok(_projects),
  '/projects/workflows/by-ids': const ApiResult.ok(_workflows),
  '/audit-events': const ApiResult.ok(_audit),
};

Widget _app(Widget body) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: true),
  home: Scaffold(body: body),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  testWidgets('the three cards say what the web says', (tester) async {
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(ClientPage(api: _RecordingApi(_answers()), clientId: 38)),
    );
    await _settle(tester);

    // Service lines: the eyebrow, the title, the sub-card and its project.
    expect(find.text('خطوط الخدمة'), findsOneWidget);
    expect(find.text('الخدمات والأعمال النشطة'), findsOneWidget);
    expect(find.text('إضافة خدمة'), findsOneWidget);
    expect(find.text('الخدمة'), findsOneWidget);
    expect(find.text('SOCIAL MEDIA'), findsOneWidget);
    expect(find.text('prime print'), findsOneWidget);

    // Attention: the open count is the number of rows under it.
    expect(find.text('تنبيه'), findsOneWidget);
    expect(find.text('يحتاج إلى انتباه واعتمادات'), findsOneWidget);
    // The count is pinned left-to-right inside the Arabic paragraph with
    // bidi isolates, so the number stays in front of its word.
    expect(find.textContaining('1 open'), findsOneWidget);
    // Twice on purpose: once under its service line, once as the row that
    // needs attention. The same project, drawn where each card needs it.
    expect(find.text('حملة الشتاء'), findsNWidgets(2));

    // Activity: the count, the action in the web's wording, the actor.
    expect(find.text('المساءلة'), findsOneWidget);
    expect(find.text('النشاط'), findsOneWidget);
    expect(find.textContaining('1 events'), findsOneWidget);
    expect(find.text('Workflow purged'), findsOneWidget);
    expect(find.text('Internal user #1'), findsOneWidget);

    // The panel that said these were web-only is gone.
    expect(find.text('اللي لسه مش على الديسكتوب'), findsNothing);
  });

  testWidgets('a client with no services shows the web empty state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        ClientPage(
          api: _RecordingApi(_answers(withServices: false)),
          clientId: 38,
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('لا توجد خدمات بعد'), findsOneWidget);
    expect(find.text('لا يملك هذا العميل خطوط خدمة بعد'), findsOneWidget);
    expect(
      find.text('أضف واحدًا أعلاه لبدء إنشاء مشاريع تحته.'),
      findsOneWidget,
    );
  });

  testWidgets('adding a service posts the name to the client path', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_app(ClientPage(api: api, clientId: 38)));
    await _settle(tester);

    await tester.tap(find.text('إضافة خدمة'));
    await _settle(tester);
    expect(find.text('خط الخدمة'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('client-service-line-picker')));
    await _settle(tester);
    await tester.tap(find.text('BRANDING').last);
    await _settle(tester);
    await tester.tap(find.text('إضافة خدمة').last);
    await _settle(tester);

    expect(api.writes, hasLength(1));
    expect(api.writes.single.method, 'POST');
    expect(api.writes.single.path, '/internal/services/38');
    expect(api.writes.single.body, {'service_line_name': 'BRANDING'});
  });

  testWidgets('deleting a service asks first, then deletes its row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_app(ClientPage(api: api, clientId: 38)));
    await _settle(tester);

    await tester.tap(find.text('حذف'));
    await _settle(tester);
    // The second «حذف» is the confirmation the card asked for.
    await tester.tap(find.text('حذف').last);
    await _settle(tester);

    expect(api.writes.single.method, 'DELETE');
    expect(api.writes.single.path, '/internal/services/31');
  });
}

/// The same fixtures these tests use, for the frame renderer.
PageApi frameApi() => _RecordingApi(_answers());
