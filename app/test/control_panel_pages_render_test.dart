// Real renders of the nine لوحة التحكم screens, on the data the live system
// holds today.
//
// These are not mockups: each one pumps the page widget the shell mounts, with
// the workspace theme, the Arabic locale and the bundled Cairo face, at the
// same 1440x900 viewport the web page was read at. The fixtures are copied from
// the live pages' own answers (same database, same row counts, same run log,
// same audit rows), so a picture here and a picture of the web are a comparison
// of the two programs and not of two different data sets.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/design/desktop_tokens.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/control_panel/assignment_exceptions_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/audit_log_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/backup_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/backup_schedule_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/communication_settings_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/escalations_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/follow_ups_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/system_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/workspace_modules_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/workspace_visibility_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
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
  theme: DesktopTheme.dark(arabic: true),
  home: home,
);

/// Answers each path with the body the live API returns for it.
class _LiveAnswers implements ApiTransport {
  _LiveAnswers(this.answers);
  final Map<String, Object?> answers;

  @override
  Future<ApiResult> send(ApiRequest request) async {
    final body = answers[request.path];
    if (body == null) return const ApiResult.notFound();
    return ApiResult.ok(body);
  }
}

PageApi _api(Map<String, Object?> answers) => PageApi(
  app: AppState()..seed(userName: 'Fixture'),
  transport: _LiveAnswers(answers),
);

// ------------------------------------------------------------------ fixtures
// Copied from the live pages on 2026-12-20.

Map<String, Object?> _system() => {
  '/control-panel/system': {
    'database': 'postgres',
    'environment': 'production',
    'migrations_applied': 114,
    'latest_migration_file': '114_current_stage_trigger.sql',
    'latest_migration_version': 114,
    'latest_applied_at': '2026-12-17T18:21:00+02:00',
    'tables': [
      {'table': 'app_user', 'rows': 18},
      {'table': 'backup_run', 'rows': 82},
      {'table': 'client', 'rows': 19},
      {'table': 'communication_room', 'rows': 10},
      {'table': 'complaint', 'rows': 0},
      {'table': 'department', 'rows': 6},
      {'table': 'organizational_role', 'rows': 9},
      {'table': 'project', 'rows': 12},
      {'table': 'service', 'rows': 16},
      {'table': 'task', 'rows': 53},
    ],
  },
};

Map<String, Object?> _backup() => {
  '/backup/runs': {
    'items': [
      {
        'id': 88,
        'run_type': 'scheduled',
        'status': 'succeeded',
        'size_bytes': 3229614,
        'started_at': '2026-12-19T23:00:00+02:00',
        'finished_at': '2026-12-19T23:00:00+02:00',
        'trigger': 'schedule',
      },
      {
        'id': 87,
        'run_type': 'scheduled',
        'status': 'succeeded',
        'size_bytes': 3219128,
        'started_at': '2026-12-19T16:45:00+02:00',
        'finished_at': '2026-12-19T16:45:00+02:00',
        'trigger': 'schedule',
      },
      {
        'id': 1,
        'run_type': 'manual',
        'status': 'failed',
        'size_bytes': null,
        'started_at': '2026-12-19T11:59:00+02:00',
        'finished_at': '2026-12-19T16:45:00+02:00',
        'message': 'The backup process stopped before it finished; no completion was recorded.',
      },
      {
        'id': 86,
        'run_type': 'scheduled',
        'status': 'succeeded',
        'size_bytes': 3208642,
        'started_at': '2026-12-18T07:00:00+02:00',
        'finished_at': '2026-12-18T07:00:00+02:00',
        'trigger': 'schedule',
      },
    ],
  },
  '/backup/schedule': {
    'frequency': 'daily',
    'run_time_utc': '23:00:00',
    'is_enabled': true,
    'last_run_at': '2026-12-19T23:00:00+02:00',
    'updated_at': '2026-12-09T14:15:00+02:00',
  },
  // The web validates a run before it will offer the confirmation.
  '/backup/runs/88/validate': {'valid': true},
};

Map<String, Object?> _schedule() => {
  '/backup/schedule': {
    'frequency': 'daily',
    'day_of_week': null,
    'run_time_utc': '23:00:00',
    'is_enabled': true,
    'last_run_at': '2026-12-19T23:00:00+02:00',
    'updated_at': '2026-12-09T14:15:00+02:00',
  },
};

Map<String, Object?> _modules() => {
  '/workspace/modules': {
    'items': [
      {'code': 'access', 'name': 'الوصول', 'description': 'بيانات دخول الموظف، إنشاء الحساب، إعادة تعيين كلمة المرور، وحالة المسؤول التقني.'},
      {'code': 'clients', 'name': 'العملاء', 'description': 'العملاء، الخدمات، المشاريع، الشكاوى.'},
      {'code': 'communication', 'name': 'التواصل', 'description': 'مركز التواصل، الإشعارات.'},
      {'code': 'control_panel', 'name': 'لوحة التحكم', 'description': 'إدارة النظام للمسؤولين: الهيكل، الحسابات، الأمان، سجل التدقيق.'},
      {'code': 'finance', 'name': 'المالية', 'description': 'الفواتير، المدفوعات، المصروفات، الرواتب، الفترات المالية، التقارير المالية.'},
      {'code': 'people', 'name': 'الأفراد', 'description': 'الموظفين، التوظيف.'},
      {'code': 'performance', 'name': 'الأداء', 'description': 'مؤشرات الأداء، التقارير، SLA.'},
      {'code': 'work', 'name': 'الشغل', 'description': 'المهام، خط سير التشغيل، الإلغاءات، الاعتمادات، محطة النشر.'},
    ],
  },
};

Map<String, Object?> _communication() => {
  '/communications/providers': {
    'items': [
      {'id': 1, 'code': 'google_meet', 'name': 'Google Meet', 'is_native': false, 'is_enabled': false},
      {'id': 2, 'code': 'jitsi', 'name': 'Jitsi Meet', 'is_native': false, 'is_enabled': true},
      {'id': 3, 'code': 'teams', 'name': 'Microsoft Teams', 'is_native': false, 'is_enabled': false},
      {'id': 4, 'code': 'native', 'name': 'G-Empire Native', 'is_native': true, 'is_enabled': true},
      {'id': 5, 'code': 'zoom', 'name': 'Zoom', 'is_native': false, 'is_enabled': false},
    ],
  },
  '/communications/policies': {'items': <Object?>[]},
};

Map<String, Object?> _visibility() => {
  '/internal/workspace/visibility': {
    'module': 'work',
    'description': 'Tasks, Operations Pipeline, Cancellations, Approvals, Publishing Station.',
    'role_defaults': {
      'owner': true,
      'operations_manager': true,
      'operations_coordinator': true,
      'account_manager': true,
      'team_leader': true,
      'team_member': true,
    },
    'departments': [
      {'name': 'MANAGMENT TEAM', 'is_visible': null},
      {'name': 'ACCOUNT MANAGMENT', 'is_visible': null},
      {'name': 'CONTENT TEAM', 'is_visible': null},
      {'name': 'DESIGN TEAM', 'is_visible': null},
      {'name': 'PHOTOGRAPHY', 'is_visible': null},
      {'name': 'VIDEOGRAPHY', 'is_visible': null},
    ],
  },
};

Map<String, Object?> _escalations() => {
  '/escalations': {'items': <Object?>[], 'total': 0},
};

Map<String, Object?> _followUps() => {
  '/internal/follow-ups': {'items': <Object?>[], 'total': 0},
};

Map<String, Object?> _exceptions() => {
  '/assignment-exceptions': {'items': <Object?>[], 'total': 0},
};

Map<String, Object?> _audit() => {
  '/audit-events': {
    'items': [
      {
        'id': 2507,
        'occurred_at': '2026-12-19T23:43:00+02:00',
        'actor_type': 'internal_user',
        'actor_id': 1,
        'action': 'backup_restore_reverted',
        'action_label': 'الاسترجاع اتراجع',
        'entity_label': 'backup restore run #4',
        'reason': null,
      },
      {
        'id': 2506,
        'occurred_at': '2026-12-19T23:00:00+02:00',
        'actor_type': 'system',
        'action': 'backup_completed',
        'action_label': 'نسخة احتياطية اكتملت',
        'entity_label': 'نسخة احتياطية #88',
        'reason': null,
      },
      {
        'id': 2505,
        'occurred_at': '2026-12-19T21:24:00+02:00',
        'actor_type': 'internal_user',
        'actor_id': 1,
        'action': 'backup_restore_reverted',
        'action_label': 'الاسترجاع اتراجع',
        'entity_label': 'backup restore run #3',
        'reason': null,
      },
      {
        'id': 2504,
        'occurred_at': '2026-12-19T21:11:00+02:00',
        'actor_type': 'internal_user',
        'actor_id': 34,
        'action': 'employee_updated',
        'action_label': 'بيانات موظف اتعدلت',
        'entity_label': 'موظف #34',
        'reason': 'fields: job_title',
      },
      {
        'id': 2503,
        'occurred_at': '2026-12-19T20:39:00+02:00',
        'actor_type': 'internal_user',
        'actor_id': 1,
        'action': 'employee_account_created',
        'action_label': 'حساب موظف اتعمل',
        'entity_label': 'internal user credential #34',
        'reason': null,
      },
      {
        'id': 2502,
        'occurred_at': '2026-12-19T17:01:00+02:00',
        'actor_type': 'internal_user',
        'actor_id': 1,
        'action': 'attendance network approved',
        'action_label': 'attendance network approved',
        'entity_label': 'attendance #0',
        'reason': 'ip=197.43.204.187; by=1; at=2026-12-19T15:01:45',
      },
      {
        'id': 2501,
        'occurred_at': '2026-12-19T16:55:00+02:00',
        'actor_type': 'internal_user',
        'actor_id': 4,
        'action': 'attendance punch attempt',
        'action_label': 'attendance punch attempt',
        'entity_label': 'موظف #4',
        'reason': 'route=unverified; ip=197.43.204.187; code_supplied=False',
      },
      {
        'id': 2500,
        'occurred_at': '2026-12-19T16:54:00+02:00',
        'actor_type': 'internal_user',
        'actor_id': 5,
        'action': 'attendance punch attempt',
        'action_label': 'attendance punch attempt',
        'entity_label': 'موظف #5',
        'reason': 'route=unverified; ip=197.43.204.187; code_supplied=False',
      },
    ],
    'total': 2507,
    'page': 1,
    'page_size': 25,
  },
};

Future<void> _render(
  WidgetTester tester,
  Widget page,
  String golden, {
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _shell(Scaffold(backgroundColor: DesktopTokens.canvas, body: page)),
  );
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$golden'),
  );
}

void main() {
  setUpAll(() async {
    await _loadFont(
      'Roboto',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    await _loadFont('Cairo', 'assets/fonts/cairo-variable.ttf');
    await _loadFont(
      'MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  testWidgets('control panel: communication settings', (tester) async {
    await _render(
      tester,
      ControlPanelCommunicationPage(api: _api(_communication())),
      'control_communication.png',
    );
    expect(find.text('إعدادات التواصل'), findsOneWidget);
    expect(find.text('Jitsi Meet'), findsWidgets);
    expect(find.text('مفعَّل'), findsWidgets);
  });

  testWidgets('control panel: backup and recovery', (tester) async {
    await _render(tester, ControlPanelBackupPage(api: _api(_backup())), 'control_backup.png');
    expect(find.text('النسخ الاحتياطي والاستعادة'), findsOneWidget);
    expect(find.text('3.08 MB'), findsOneWidget);
    expect(find.text('استعادة...'), findsWidgets);
  });

  testWidgets('control panel: the restore asks for a validation, then the phrase', (
    tester,
  ) async {
    await _render(tester, ControlPanelBackupPage(api: _api(_backup())), 'control_backup.png');
    await tester.tap(find.text('استعادة...').first);
    await tester.pumpAndSettle();
    expect(find.text('1. Validate'), findsOneWidget);
    expect(find.text('2. Restore (destructive)'), findsNothing);

    await tester.tap(find.text('1. Validate'));
    await tester.pumpAndSettle();
    expect(find.text('2. Restore (destructive)'), findsOneWidget);
    expect(find.text('RESTORE 88'), findsWidgets);
  });

  testWidgets('control panel: backup schedule', (tester) async {
    await _render(
      tester,
      ControlPanelBackupSchedulePage(api: _api(_schedule())),
      'control_backup_schedule.png',
    );
    expect(find.text('جدولة النسخ الاحتياطي'), findsOneWidget);
    expect(find.text('23:00:00'), findsOneWidget);
    expect(find.text('نعم'), findsOneWidget);
  });

  testWidgets('control panel: workspace modules', (tester) async {
    await _render(
      tester,
      ControlPanelWorkspaceModulesPage(api: _api(_modules())),
      'control_workspace_modules.png',
    );
    expect(find.text('وحدات مساحة العمل'), findsOneWidget);
    expect(find.text('8 وحدة'), findsOneWidget);
    expect(find.text('control_panel'), findsOneWidget);
  });

  testWidgets('control panel: system and data', (tester) async {
    await _render(tester, ControlPanelSystemPage(api: _api(_system())), 'control_system.png');
    expect(find.text('النظام والبيانات'), findsOneWidget);
    expect(find.text('114'), findsWidgets);
    expect(find.text('app_user'), findsOneWidget);
    expect(find.text('53'), findsOneWidget);
  });

  testWidgets('control panel: workspace visibility', (tester) async {
    await _render(
      tester,
      ControlPanelWorkspaceVisibilityPage(api: _api(_visibility())),
      'control_workspace_visibility.png',
    );
    expect(find.text('ظهور مساحة العمل'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text('MANAGMENT TEAM'), findsOneWidget);
  });

  testWidgets('escalations: the empty queue', (tester) async {
    await _render(tester, EscalationsPage(api: _api(_escalations())), 'control_escalations.png');
    expect(find.text('مفيش تصعيدات'), findsOneWidget);
    expect(find.text('كل الحالات'), findsOneWidget);
  });

  testWidgets('follow-ups: the empty list', (tester) async {
    await _render(tester, FollowUpsPage(api: _api(_followUps())), 'control_follow_ups.png');
    expect(find.text('مفيش متابعات مسجلة'), findsOneWidget);
  });

  testWidgets('assignment exceptions: the filtered queue', (tester) async {
    await _render(
      tester,
      AssignmentExceptionsPage(api: _api(_exceptions())),
      'control_assignment_exceptions.png',
    );
    expect(find.text('الإجمالي 0'), findsOneWidget);
    expect(find.text('لا توجد استثناءات تكليف مطابقة لهذا الفلتر'), findsOneWidget);
  });

  testWidgets('audit log: the actor rules, the page and the pager', (tester) async {
    await _render(tester, AuditLogPage(api: _api(_audit())), 'control_audit_log.png');
    expect(find.text('سجل التدقيق'), findsOneWidget);
    expect(find.text('الاسترجاع اتراجع'), findsWidgets);
    expect(find.textContaining('2507'), findsOneWidget);
  });
}
