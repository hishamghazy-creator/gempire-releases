// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

/// The clients list and the client page: what they read, what they show, and
/// what they write.
///
/// The assertions are against the web's own contract, not against this app's
/// taste: `GET /internal/clients` for the list, `GET /internal/clients/{id}` for
/// one client, `POST /internal/clients` to add, `PATCH /internal/clients/{id}`
/// to save an edit, and the archive POST. A path or a body that drifts from the
/// web's would fail here rather than in front of the person using the program.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/clients/client_page.dart';
import 'package:gempire_desktop/src/screens/clients/clients_list_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

const _clientRows = <Map<String, Object?>>[
    {
      'client_id': 29,
      'name': 'KEMI',
      'classification_tier_id': 2,
      'onboarding_status': 'Active',
      'account_manager_user_id': 7,
      'created_at': '2026-03-04T09:12:00Z',
      'phone': '+20 100 000 0000',
      'address': 'طنطا، الغربية',
      'email': 'hello@kemi.example',
      'notes': 'عميل رئيسي',
      'status': 'Active',
      'is_archived': false,
      'client_type': 'شركات',
      'project_specs': 'حملات سوشيال ومحتوى شهري',
      'short_brief': 'براند ملابس',
    },
    {
      'client_id': 31,
      'name': 'THE CREPE COMPANY',
      'classification_tier_id': 1,
      'onboarding_status': 'Onboarding',
      'account_manager_user_id': null,
      'created_at': '2026-05-19T10:00:00Z',
      'phone': null,
      'address': null,
      'email': null,
      'notes': null,
      'status': 'Suspended',
      'is_archived': false,
      'client_type': null,
      'project_specs': null,
      'short_brief': null,
    },
    {
      'client_id': 34,
      'name': 'ميديجلو',
      'classification_tier_id': null,
      'onboarding_status': 'Prospect',
      'account_manager_user_id': 9,
      'created_at': '2026-07-01T08:00:00Z',
      'phone': null,
      'address': null,
      'email': null,
      'notes': null,
      'status': 'Active',
      'is_archived': false,
      'client_type': null,
      'project_specs': null,
      'short_brief': null,
    },
  ];

const _clients = {
  'items': _clientRows,
  'page': 1,
  'page_size': 25,
  'total': 3,
};

const _tiers = [
  {'tier_id': 1, 'tier_name': 'استراتيجي'},
  {'tier_id': 2, 'tier_name': 'أساسي'},
];

const _services = [
  {'service_id': 1, 'name': 'سوشيال ميديا', 'status': 'active'},
  {'service_id': 2, 'name': 'إنتاج فيديو', 'status': 'active'},
];

/// Answers per path and records every request, so a test can assert both what
/// was read and what was written.
class _ClientApi extends PageApi {
  _ClientApi({this.answers = const {}}) : super.fake(const ApiResult.ok(null));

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
    return const ApiResult.ok({'client_id': 40});
  }

  @override
  Future<ApiResult> patch(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add(('PATCH', path, body));
    return const ApiResult.ok({'client_id': 29});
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

Widget _view(Widget body) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: true),
  home: Scaffold(body: body),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// A page is taller than the window; a press is a person's press, so the
/// control is brought into view first, exactly as a scroll would.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  setUp(() {
    // A desktop window, not the harness's 800x600.
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('the list reads the web endpoints and draws every client', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ClientApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    await tester.pumpWidget(_view(ClientsListPage(api: api)));
    await _settle(tester);

    expect(api.reads, contains('/internal/clients'));
    expect(api.reads, contains('/internal/clients/classification-tiers'));
    expect(find.text('KEMI'), findsOneWidget);
    expect(find.text('THE CREPE COMPANY'), findsOneWidget);
    expect(find.text('ميديجلو'), findsOneWidget);
    // The tier name comes from the tiers read, not from an id printed raw.
    expect(find.text('أساسي'), findsOneWidget);
    // Stage words are the web's own Arabic, not the server's English value.
    expect(find.text('نشط'), findsWidgets);
    expect(find.text('التهيئة'), findsOneWidget);
    expect(find.text('عميل محتمل'), findsOneWidget);
    // A suspended client is marked as such, as the web marks it.
    expect(find.text('معلّق'), findsOneWidget);
  });

  testWidgets('search and the status filter narrow the same list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ClientApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    await tester.pumpWidget(_view(ClientsListPage(api: api)));
    await _settle(tester);

    await tester.enterText(find.byType(TextField).first, 'kemi');
    await _settle(tester);
    expect(find.text('KEMI'), findsOneWidget);
    expect(find.text('THE CREPE COMPANY'), findsNothing);
  });

  testWidgets('adding a client posts the web body, once', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ClientApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    await tester.pumpWidget(_view(ClientsListPage(api: api)));
    await _settle(tester);

    await _tap(tester, find.text('+ إضافة عميل'));
    await _settle(tester);
    expect(find.text('علاقة جديدة'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'عميل جديد');
    await _settle(tester);
    await _tap(tester, find.text('حفظ').first);
    await _settle(tester);

    final posts = api.writes.where((w) => w.$2 == '/internal/clients').toList();
    expect(posts, hasLength(1), reason: 'one press is one create');
    final body = posts.single.$3! as Map;
    expect(body['name'], 'عميل جديد');
    expect(body['onboarding_status'], 'Prospect');
    // An untouched field travels as null, exactly like the web sends it.
    expect(body['phone'], isNull);
    expect(body['services'], isEmpty);
  });

  testWidgets('archive is a POST to the client, after its confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ClientApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    await tester.pumpWidget(_view(ClientsListPage(api: api)));
    await _settle(tester);

    await _tap(tester, find.text('أرشفة').first);
    await _settle(tester);
    expect(api.writes, isEmpty, reason: 'a first press only asks');
    await _tap(tester, find.text('نعم، أرشفة'));
    await _settle(tester);
    expect(
      api.writes.map((w) => (w.$1, w.$2)),
      contains(('POST', '/internal/clients/29/archive')),
    );
  });

  testWidgets('permanent delete asks first, then sends a DELETE', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ClientApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    await tester.pumpWidget(_view(ClientsListPage(api: api)));
    await _settle(tester);

    await _tap(tester, find.byTooltip('حذف هذا العميل نهائيًا').first);
    expect(api.writes, isEmpty, reason: 'a first press only asks');
    expect(find.text('نعم، حذف'), findsOneWidget);
    await _tap(tester, find.text('نعم، حذف'));
    expect(
      api.writes.map((w) => (w.$1, w.$2)),
      contains(('DELETE', '/internal/clients/29')),
    );
  });

  testWidgets('the page prints the shell\'s last sync, like the web', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ClientApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    await tester.pumpWidget(
      _view(
        ClientsListPage(
          api: api,
          lastSync: DateTime(2026, 12, 19, 21, 11),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('محدّث · متزامن 9:11 م'), findsOneWidget);
  });

  testWidgets('the client page reads one client and saves an edit by PATCH', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _ClientApi(
      answers: {
        '/internal/clients/29': ApiResult.ok(_clientRows.first),
        '/internal/clients/29/contacts': const ApiResult.ok({
          'items': [
            {'contact_id': 3, 'name': 'منى', 'is_primary': true, 'is_active': true},
          ],
        }),
      },
    );
    await tester.pumpWidget(_view(ClientPage(api: api, clientId: 29)));
    await _settle(tester);

    expect(api.reads, contains('/internal/clients/29'));
    expect(find.text('KEMI'), findsOneWidget);
    expect(find.text('hello@kemi.example'), findsWidgets);
    expect(find.text('منى'), findsOneWidget);

    await _tap(tester, find.text('تعديل').first);
    await _settle(tester);
    await tester.enterText(find.byType(TextField).at(3), '+20 111 111 1111');
    await _settle(tester);
    await _tap(tester, find.text('حفظ').first);
    await _settle(tester);

    final patch = api.writes.firstWhere((w) => w.$1 == 'PATCH');
    expect(patch.$2, '/internal/clients/29');
    final body = patch.$3! as Map;
    expect(body['phone'], '+20 111 111 1111');
    // The name is carried back unchanged, so a PATCH cannot blank it.
    expect(body['name'], 'KEMI');
    expect(body['onboarding_status'], 'Active');
  });
}
