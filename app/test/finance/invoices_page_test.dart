// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/finance/invoices_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

const _empty = ApiResult.ok({
  'items': [],
  'page': 1,
  'page_size': 25,
  'total': 0,
});

class _InvoiceApi extends PageApi {
  _InvoiceApi({this.read = _empty}) : super.fake(read);

  final ApiResult read;
  final gets = <(String, Map<String, String>)>[];
  final posts = <(String, Object?)>[];

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    gets.add((path, query));
    return read;
  }

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    posts.add((path, body));
    return const ApiResult.ok({'invoice_id': 4});
  }
}

Widget _view(Widget body, GlobalKey paintKey) => RepaintBoundary(
  key: paintKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: DesktopTheme.dark(arabic: true),
    home: Scaffold(body: body),
  ),
);

Future<void> _capture(
  WidgetTester tester,
  GlobalKey paintKey,
  String env,
) async {
  final path = Platform.environment[env];
  if (path == null) return;
  final boundary =
      paintKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await File(path).writeAsBytes(bytes.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await cairo.load();
  });

  testWidgets('renders the Arabic body and creates a draft using PageApi', (
    tester,
  ) async {
    // 1280x720 reference less the shell and scrollbar: body only, not a fake rail.
    await tester.binding.setSurfaceSize(const Size(1030, 672));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _InvoiceApi();
    final paintKey = GlobalKey();
    await tester.pumpWidget(_view(InvoicesPage(api: api), paintKey));
    await tester.pumpAndSettle();
    expect(api.gets.single.$1, '/invoices');
    expect(api.gets.single.$2, isEmpty);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));
    expect(
      tester.getRect(fields.at(0)).left,
      greaterThan(tester.getRect(fields.at(1)).left),
    );
    expect(tester.widget<TextField>(fields.at(2)).controller?.text, 'USD');
    expect(tester.takeException(), isNull);

    await _capture(tester, paintKey, 'FINANCE_INVOICE_PREVIEW');

    final submit = find.text('إنشاء مسودة فاتورة');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(api.posts, isEmpty);
    await tester.enterText(fields.at(0), '14');
    await tester.enterText(fields.at(1), '32');
    await tester.enterText(fields.at(2), 'EGP');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(api.posts.single.$1, '/invoices');
    expect(api.posts.single.$2, {
      'client_id': 14,
      'project_id': 32,
      'currency': 'EGP',
    });
    expect(api.gets, hasLength(2));
  });

  testWidgets('empty list, observed options, and filtering use the server', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1030, 672));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _InvoiceApi();
    final paintKey = GlobalKey();
    await tester.pumpWidget(_view(InvoicesPage(api: api), paintKey));
    await tester.pumpAndSettle();
    final scrollable = find
        .descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    final scroll = tester.state<ScrollableState>(scrollable).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('الإجمالي 0').hitTestable(), findsOneWidget);
    expect(
      find.text('لا توجد فواتير مطابقة لهذه الفلاتر').hitTestable(),
      findsOneWidget,
    );
    await _capture(tester, paintKey, 'FINANCE_INVOICE_EMPTY');
    await tester.tap(find.text('كل الحالات').hitTestable());
    await tester.pumpAndSettle();
    for (final option in ['تم الإصدار', 'إبطال', 'ملغاة']) {
      expect(find.text(option).hitTestable(), findsOneWidget);
    }
    await _capture(tester, paintKey, 'FINANCE_INVOICE_FILTER');
    await tester.tap(find.text('تم الإصدار').hitTestable());
    await tester.pumpAndSettle();
    expect(api.gets.last.$1, '/invoices');
    expect(api.gets.last.$2, {'status': 'issued'});
  });

  testWidgets('locked data is silent and unauthorized is passed to the shell', (
    tester,
  ) async {
    var expired = 0;
    await tester.pumpWidget(
      _view(
        InvoicesPage(
          api: _InvoiceApi(read: const ApiResult.locked()),
          onUnauthorized: () => expired++,
        ),
        GlobalKey(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(expired, 0);
    await tester.pumpWidget(
      _view(
        InvoicesPage(
          api: _InvoiceApi(read: const ApiResult.unauthorized()),
          onUnauthorized: () => expired++,
        ),
        GlobalKey(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(expired, 1);
  });
}
