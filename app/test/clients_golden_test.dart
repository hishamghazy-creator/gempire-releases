// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

/// Renders of the two client screens, at the size the office PC runs them.
///
/// These are Flutter renders of the app's real widgets with its own bundled
/// Cairo font, produced by the test renderer. They are not a photograph of the
/// installed Windows program: this machine has no Windows toolchain. What they
/// do prove is that the page this build draws - every string, every edge,
/// every gap - is the page described here, and they can be regenerated with
/// `flutter test --update-goldens test/clients_golden_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/clients/client_page.dart';
import 'package:gempire_desktop/src/screens/clients/clients_list_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

/// Fixture records, not the company's live clients: the same rule the repo's
/// other renders follow. The shape and the words are the real ones.
const _rows = <Map<String, Object?>>[
  {
    'client_id': 29,
    'name': 'KEMI',
    'classification_tier_id': 2,
    'onboarding_status': 'Active',
    'created_at': '2026-03-04T09:12:00Z',
    'phone': '+20 100 123 4567',
    'email': 'hello@kemi.example',
    'address': 'طنطا، الغربية',
    'status': 'Active',
    'is_archived': false,
    'client_type': 'شركات',
    'project_specs': 'حملات سوشيال ومحتوى شهري',
    'short_brief': 'براند ملابس',
    'notes': 'عميل رئيسي — تجديد كل 6 شهور',
  },
  {
    'client_id': 31,
    'name': 'THE CREPE COMPANY',
    'classification_tier_id': 1,
    'onboarding_status': 'Onboarding',
    'created_at': '2026-05-19T10:00:00Z',
    'status': 'Suspended',
    'is_archived': false,
  },
  {
    'client_id': 34,
    'name': 'ميديجلو',
    'classification_tier_id': null,
    'onboarding_status': 'Prospect',
    'created_at': '2026-07-01T08:00:00Z',
    'status': 'Active',
    'is_archived': false,
  },
  {
    'client_id': 40,
    'name': 'بيتزا رومـا',
    'classification_tier_id': 2,
    'onboarding_status': 'Active',
    'created_at': '2026-09-12T08:00:00Z',
    'status': 'Active',
    'is_archived': false,
  },
];

const _tiers = [
  {'tier_id': 1, 'tier_name': 'استراتيجي'},
  {'tier_id': 2, 'tier_name': 'أساسي'},
];

const _services = [
  {'service_id': 1, 'name': 'سوشيال ميديا', 'status': 'active'},
  {'service_id': 2, 'name': 'إنتاج فيديو', 'status': 'active'},
  {'service_id': 3, 'name': 'تصوير', 'status': 'active'},
];

class _GoldenApi extends PageApi {
  _GoldenApi(this.answers) : super.fake(const ApiResult.ok(null));
  final Map<String, ApiResult> answers;

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => answers[path] ?? const ApiResult.ok({'items': []});
}

Widget _app(Widget body, {bool arabic = true}) => MaterialApp(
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

void main() {
  setUpAll(() async {
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await cairo.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    // The English roles ask for Segoe UI, which a Linux test machine does not
    // have; the renderer would draw its own stand-in font's boxes instead. The
    // bundled Cairo is registered under that name too, which is the fallback
    // the theme already names. On Windows the real Segoe UI is what draws.
    final segoe = FontLoader('Segoe UI')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await segoe.load();
  });

  testWidgets('clients list, 1440x900, Arabic', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _GoldenApi({
      '/internal/clients': const ApiResult.ok({
        'items': _rows,
        'page': 1,
        'page_size': 25,
        'total': 4,
      }),
      '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
      '/service-lines': const ApiResult.ok(_services),
    });
    await tester.pumpWidget(
      _app(
        ClientsListPage(
          api: api,
          lastSync: DateTime(2026, 12, 19, 21, 11),
        ),
      ),
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(ClientsListPage),
      matchesGoldenFile('goldens/clients_list_ar.png'),
    );
  });

  testWidgets('clients list with the add form open, 1440x900, Arabic', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _GoldenApi({
      '/internal/clients': const ApiResult.ok({
        'items': _rows,
        'page': 1,
        'page_size': 25,
        'total': 4,
      }),
      '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
      '/service-lines': const ApiResult.ok(_services),
    });
    await tester.pumpWidget(_app(ClientsListPage(api: api)));
    await _settle(tester);
    await tester.tap(find.text('+ إضافة عميل'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(ClientsListPage),
      matchesGoldenFile('goldens/clients_add_ar.png'),
    );
  });

  testWidgets('a card asking before it archives, 1440x900, Arabic', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _GoldenApi({
      '/internal/clients': const ApiResult.ok({
        'items': _rows,
        'page': 1,
        'page_size': 25,
        'total': 4,
      }),
      '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
      '/service-lines': const ApiResult.ok(_services),
    });
    await tester.pumpWidget(_app(ClientsListPage(api: api)));
    await _settle(tester);
    // One press on أرشفة must ask, not archive: the same two steps the web's
    // confirmingArchiveId takes.
    await tester.tap(find.text('أرشفة').first);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(ClientsListPage),
      matchesGoldenFile('goldens/clients_archive_confirm_ar.png'),
    );
  });

  testWidgets('clients list, 1440x900, English', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _GoldenApi({
      '/internal/clients': const ApiResult.ok({
        'items': _rows,
        'page': 1,
        'page_size': 25,
        'total': 4,
      }),
      '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
      '/service-lines': const ApiResult.ok(_services),
    });
    await tester.pumpWidget(_app(ClientsListPage(api: api), arabic: false));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(ClientsListPage),
      matchesGoldenFile('goldens/clients_list_en.png'),
    );
  });

  testWidgets('client page, 1440x900, Arabic', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _GoldenApi({
      '/internal/clients/29': ApiResult.ok(_rows.first),
      '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
      '/internal/clients/29/contacts': const ApiResult.ok({
        'items': [
          {
            'contact_id': 3,
            'name': 'منى عبد الله',
            'is_primary': true,
            'is_active': true,
          },
          {
            'contact_id': 4,
            'name': 'كريم فتحي',
            'is_primary': false,
            'is_active': true,
          },
          {
            'contact_id': 5,
            'name': 'سارة منصور',
            'is_primary': false,
            'is_active': false,
          },
        ],
      }),
    });
    await tester.pumpWidget(_app(ClientPage(api: api, clientId: 29)));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(ClientPage),
      matchesGoldenFile('goldens/client_page_ar.png'),
    );
  });

  testWidgets('client page in edit mode, 1440x1400, Arabic', (tester) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _GoldenApi({
      '/internal/clients/29': ApiResult.ok(_rows.first),
      '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
      '/internal/clients/29/contacts': const ApiResult.ok({'items': []}),
    });
    await tester.pumpWidget(_app(ClientPage(api: api, clientId: 29)));
    await _settle(tester);
    await tester.tap(find.text('تعديل').first);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(ClientPage),
      matchesGoldenFile('goldens/client_page_edit_ar.png'),
    );
  });
}
