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
    expect(find.text('البصمة متسجلتش'), findsOneWidget);
    app.dispose();
  });

  testWidgets('a card with nothing to show says so instead of going blank', (
    tester,
  ) async {
    final app = AppState()..seed(userName: 'HISHAM GHAZY');
    await _pump(tester, PageApi.fake(const ApiResult.offline()), app);

    expect(
      find.text('لا توجد استثناءات. كل ما يعرفه النظام يسير بشكل طبيعي.'),
      findsOneWidget,
    );
    expect(find.text('مفيش مهام مستحقة عليك دلوقتي.'), findsOneWidget);
    expect(find.text('مفيش حد ظاهر دلوقتي.'), findsOneWidget);
    app.dispose();
  });
}
