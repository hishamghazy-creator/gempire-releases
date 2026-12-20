// Frames of the six control-panel screens, rendered on this machine so the
// round's reviewer can look at them beside the web pages they stand for.
///
/// They are plain PNGs, not shared goldens: run
/// `flutter test test/frames/control_panel_frames.dart --update-goldens` to
/// write them into `test/frames/`, and nothing asserts against them. The file
/// is deliberately not named `*_test.dart`, so the suite does not run it.
///
/// The fixtures are the live API's own answers for the same rows the web
/// screenshots show, so a picture here and a picture of the web compare two
/// programs and not two different data sets.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/control_panel/access_accounts_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/access_permissions_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/control_panel_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/financial_permissions_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/roles_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/service_lines_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

class _Api extends PageApi {
  _Api(this.answers) : super.fake(const ApiResult.ok(null));

  final Map<String, ApiResult> answers;

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => answers[path] ?? const ApiResult.ok([]);

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async => const ApiResult.ok({'ok': true});

  @override
  Future<ApiResult> put(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async => const ApiResult.ok({'ok': true});

  @override
  Future<ApiResult> patch(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async => const ApiResult.ok({'ok': true});

  @override
  Future<ApiResult> delete(
    String path, {
    Map<String, String> query = const {},
  }) async => const ApiResult.ok({'ok': true});
}

const _employees = {
  'items': [
    {'user_id': 1, 'name': 'HISHAM GHAZY', 'organizational_role_id': 1, 'department_id': 2, 'job_title': 'CEO', 'is_active': true, 'is_technical_administrator': true, 'created_at': '2026-09-16T23:40:44'},
    {'user_id': 34, 'name': 'Instinct Review - not staff', 'organizational_role_id': 18, 'department_id': null, 'job_title': null, 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-12-19T20:38:00'},
    {'user_id': 3, 'name': 'MOSTAPHA GHAZY', 'organizational_role_id': 1, 'department_id': 2, 'job_title': null, 'is_active': true, 'is_technical_administrator': true, 'created_at': '2026-09-17T00:08:07'},
    {'user_id': 33, 'name': 'Play Review - not a staff account', 'organizational_role_id': 18, 'department_id': null, 'job_title': "Google Play reviewer (read only)", 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-12-08T10:00:00'},
    {'user_id': 31, 'name': 'Play Reviewer — Demo', 'organizational_role_id': null, 'department_id': null, 'job_title': null, 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-12-08T09:00:00'},
    {'user_id': 5, 'name': 'ابراهيم الجوهرى', 'organizational_role_id': 8, 'department_id': 5, 'job_title': 'Designer', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-09-20T10:00:00'},
    {'user_id': 6, 'name': 'احمد عجاج', 'organizational_role_id': 10, 'department_id': 6, 'job_title': 'photographer', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-09-20T10:05:00'},
    {'user_id': 2, 'name': 'الاء ابو النجا', 'organizational_role_id': 12, 'department_id': 2, 'job_title': 'OPERATION CO-ORDENATOR', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-09-17T00:00:53'},
    {'user_id': 7, 'name': 'بسنت', 'organizational_role_id': 13, 'department_id': 3, 'job_title': 'Account manager', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-09-20T10:10:00'},
    {'user_id': 9, 'name': 'تقى', 'organizational_role_id': 13, 'department_id': 3, 'job_title': 'Account manager', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-09-20T10:15:00'},
    {'user_id': 4, 'name': 'حسن ابو النور', 'organizational_role_id': 8, 'department_id': 5, 'job_title': 'Designer', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-09-25T16:40:58'},
    {'user_id': 10, 'name': 'حسن الغرباوي', 'organizational_role_id': 18, 'department_id': 7, 'job_title': 'videographer', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-09-25T17:00:00'},
    {'user_id': 19, 'name': 'سلمى محمود', 'organizational_role_id': 13, 'department_id': 3, 'job_title': 'Account manager', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-10-01T10:00:00'},
    {'user_id': 8, 'name': 'شادى', 'organizational_role_id': 8, 'department_id': 5, 'job_title': 'DESIGNER', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-10-01T10:00:00'},
    {'user_id': 20, 'name': 'عبد الرحمن قاسم', 'organizational_role_id': 18, 'department_id': 7, 'job_title': 'videographer', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-10-02T10:00:00'},
    {'user_id': 21, 'name': 'مهاب', 'organizational_role_id': 13, 'department_id': 3, 'job_title': 'Account manager', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-10-03T10:00:00'},
    {'user_id': 22, 'name': 'نغم', 'organizational_role_id': 18, 'department_id': 7, 'job_title': 'videographer', 'is_active': true, 'is_technical_administrator': false, 'created_at': '2026-10-04T10:00:00'},
  ],
};

const _departments = [
  {
    'department_id': 2,
    'department_name': 'MANAGMENT TEAM',
    'status': 'active',
    'roles': [],
    'parent_department_id': null,
    'head_user_id': 1,
  },
  {
    'department_id': 3,
    'department_name': 'ACCOUNT MANAGMENT',
    'status': 'active',
    'roles': [],
    'parent_department_id': 2,
    'head_user_id': null,
  },
  {
    'department_id': 4,
    'department_name': 'CONTENT TEAM',
    'status': 'active',
    'roles': [],
    'parent_department_id': 3,
    'head_user_id': null,
  },
  {
    'department_id': 5,
    'department_name': 'DESIGN TEAM',
    'status': 'active',
    'roles': [],
    'parent_department_id': 2,
    'head_user_id': null,
  },
  {
    'department_id': 6,
    'department_name': 'PHOTOGRAPHY',
    'status': 'active',
    'roles': [],
    'parent_department_id': 2,
    'head_user_id': null,
  },
  {
    'department_id': 7,
    'department_name': 'VIDEOGRAPHY',
    'status': 'active',
    'roles': [],
    'parent_department_id': 2,
    'head_user_id': null,
  },
];

const _roles = [
  {
    'role_id': 1,
    'role_name': 'Owner / Co-Founder',
    'department_id': 2,
    'decision_authority_summary': 'Full system authority.',
    'canonical_tier': 'owner',
  },
  {
    'role_id': 2,
    'role_name': 'Designer',
    'department_id': null,
    'decision_authority_summary': 'Executes design work assigned by a Team Leader.',
    'canonical_tier': null,
  },
  {
    'role_id': 8,
    'role_name': 'designer',
    'department_id': 5,
    'decision_authority_summary': 'design team leader',
    'canonical_tier': null,
  },
  {
    'role_id': 9,
    'role_name': 'contenr writer',
    'department_id': 3,
    'decision_authority_summary': 'content writer team leader',
    'canonical_tier': null,
  },
  {
    'role_id': 10,
    'role_name': 'photographer',
    'department_id': 6,
    'decision_authority_summary': 'photographer team leader',
    'canonical_tier': null,
  },
  {
    'role_id': 12,
    'role_name': 'operation co-ordenator',
    'department_id': 2,
    'decision_authority_summary': 'operations',
    'canonical_tier': null,
  },
  {
    'role_id': 13,
    'role_name': 'Account manager',
    'department_id': 3,
    'decision_authority_summary': 'owns client accounts',
    'canonical_tier': null,
  },
  {
    'role_id': 18,
    'role_name': 'Play Review (read only)',
    'department_id': null,
    'decision_authority_summary': 'read only',
    'canonical_tier': null,
  },
];

const _serviceLines = [
  {'service_line_id': 2, 'name': 'BRANDING', 'status': 'active'},
  {'service_line_id': 3, 'name': 'Media production', 'status': 'active'},
  {'service_line_id': 1, 'name': 'SOCIAL MEDIA', 'status': 'active'},
];

const _audit = {
  'items': [
    {
      'audit_event_id': 2878,
      'occurred_at': '2026-12-19T23:43:51',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'backup_restore_validated',
      'related_entity_type': 'backup_restore_run',
      'related_entity_id': 4,
    },
    {
      'audit_event_id': 2877,
      'occurred_at': '2026-12-19T23:00:13',
      'actor_type': 'system',
      'actor_user_id': null,
      'action': 'backup_run_completed',
      'related_entity_type': 'backup_run',
      'related_entity_id': 88,
    },
    {
      'audit_event_id': 2876,
      'occurred_at': '2026-12-19T21:24:00',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'backup_restore_validated',
      'related_entity_type': 'backup_restore_run',
      'related_entity_id': 3,
    },
    {
      'audit_event_id': 2875,
      'occurred_at': '2026-12-19T21:11:00',
      'actor_type': 'internal_user',
      'actor_user_id': 34,
      'action': 'employee_record_updated',
      'related_entity_type': 'app_user',
      'related_entity_id': 34,
    },
    {
      'audit_event_id': 2874,
      'occurred_at': '2026-12-19T20:39:00',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'employee_account_provisioned',
      'related_entity_type': 'internal_user_credential',
      'related_entity_id': 34,
    },
    {
      'audit_event_id': 2873,
      'occurred_at': '2026-12-19T20:38:00',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'user_created',
      'related_entity_type': 'app_user',
      'related_entity_id': 34,
    },
    {
      'audit_event_id': 2872,
      'occurred_at': '2026-12-19T17:01:00',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'attendance_network_approved',
      'related_entity_type': 'attendance',
      'related_entity_id': 0,
    },
    {
      'audit_event_id': 2871,
      'occurred_at': '2026-12-19T16:55:00',
      'actor_type': 'internal_user',
      'actor_user_id': 4,
      'action': 'attendance_punch_attempt',
      'related_entity_type': 'app_user',
      'related_entity_id': 4,
    },
    {
      'audit_event_id': 2870,
      'occurred_at': '2026-12-19T15:20:00',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'service_line_created',
      'related_entity_type': 'service_line',
      'related_entity_id': 3,
    },
    {
      'audit_event_id': 2869,
      'occurred_at': '2026-12-19T14:02:00',
      'actor_type': 'internal_user',
      'actor_user_id': 2,
      'action': 'employee_record_updated',
      'related_entity_type': 'app_user',
      'related_entity_id': 8,
    },
  ],
};

const _activity = [
  {
    'user_id': 1,
    'name': 'HISHAM GHAZY',
    'email': 'admin@example.local',
    'is_active': true,
    'last_login_at': '2026-12-20T02:35:14',
    'logins_total': 179,
    'logins_last_7_days': 36,
    'has_open_session': true,
  },
  {
    'user_id': 34,
    'name': 'Instinct Review - not staff',
    'email': 'instinct-review@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-19T21:11:05',
    'logins_total': 6,
    'logins_last_7_days': 6,
    'has_open_session': true,
  },
  {
    'user_id': 3,
    'name': 'MOSTAPHA GHAZY',
    'email': 'mostapha@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-17T00:00:00',
    'logins_total': 17,
    'logins_last_7_days': 16,
    'has_open_session': false,
  },
  {
    'user_id': 33,
    'name': 'Play Review - not a staff account',
    'email': 'review@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-19T16:48:00',
    'logins_total': 10,
    'logins_last_7_days': 10,
    'has_open_session': true,
  },
  {
    'user_id': 31,
    'name': 'Play Reviewer — Demo',
    'email': 'play.reviewer',
    'is_active': true,
    'last_login_at': null,
    'logins_total': 0,
    'logins_last_7_days': 0,
    'has_open_session': false,
  },
  {
    'user_id': 5,
    'name': 'ابراهيم الجوهرى',
    'email': 'ibrahem@example.local',
    'is_active': true,
    'last_login_at': '2026-12-19T16:54:00',
    'logins_total': 15,
    'logins_last_7_days': 3,
    'has_open_session': true,
  },
  {
    'user_id': 6,
    'name': 'احمد عجاج',
    'email': 'ahmed.agag@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-16T23:01:00',
    'logins_total': 14,
    'logins_last_7_days': 2,
    'has_open_session': false,
  },
  {
    'user_id': 2,
    'name': 'الاء ابو النجا',
    'email': 'alaa@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-19T11:37:00',
    'logins_total': 30,
    'logins_last_7_days': 8,
    'has_open_session': true,
  },
  {
    'user_id': 7,
    'name': 'بسنت',
    'email': 'basant@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-17T17:34:00',
    'logins_total': 13,
    'logins_last_7_days': 9,
    'has_open_session': false,
  },
  {
    'user_id': 9,
    'name': 'تقى',
    'email': 'toqa@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-17T18:05:00',
    'logins_total': 25,
    'logins_last_7_days': 13,
    'has_open_session': false,
  },
  {
    'user_id': 4,
    'name': 'حسن ابو النور',
    'email': 'hasan.abo.nor@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-19T16:54:00',
    'logins_total': 22,
    'logins_last_7_days': 5,
    'has_open_session': true,
  },
  {
    'user_id': 10,
    'name': 'حسن الغرباوي',
    'email': 'hassan.gharabawy@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-16T23:03:00',
    'logins_total': 2,
    'logins_last_7_days': 1,
    'has_open_session': false,
  },
  {
    'user_id': 19,
    'name': 'سلمى محمود',
    'email': 'salma@gmail.com',
    'is_active': true,
    'last_login_at': '2026-12-16T23:07:00',
    'logins_total': 8,
    'logins_last_7_days': 2,
    'has_open_session': false,
  },
  {
    'user_id': 8,
    'name': 'شادى',
    'email': 'shady@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-17T16:18:00',
    'logins_total': 11,
    'logins_last_7_days': 3,
    'has_open_session': false,
  },
  {
    'user_id': 20,
    'name': 'عبد الرحمن قاسم',
    'email': 'qasem@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-16T23:02:00',
    'logins_total': 1,
    'logins_last_7_days': 1,
    'has_open_session': false,
  },
  {
    'user_id': 21,
    'name': 'مهاب',
    'email': 'mohab@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-17T17:19:00',
    'logins_total': 8,
    'logins_last_7_days': 8,
    'has_open_session': false,
  },
  {
    'user_id': 22,
    'name': 'نغم',
    'email': 'nagham@g-empire.net',
    'is_active': true,
    'last_login_at': '2026-12-16T23:08:00',
    'logins_total': 3,
    'logins_last_7_days': 2,
    'has_open_session': false,
  },
];

const _sectionAccess = {
  'user_id': 4,
  'explicit': [
    {'section_code': 'work.my_work', 'level': 'all'},
    {'section_code': 'comm.center', 'level': 'all'},
  ],
  'resolved': [
    {
      'section_code': 'work.overview',
      'module_code': 'work',
      'level': 'hidden',
      'actions': [],
      'action_details': [],
      'denied_actions': [],
      'label_ar': 'نظرة عامة',
      'label_en': 'Overview',
      'module_label_ar': 'ورك ستيشن',
      'module_label_en': 'Work Station',
      'module_order': 1,
      'nav_order': 1,
    },
    {
      'section_code': 'work.my_work',
      'module_code': 'work',
      'level': 'all',
      'actions': ['create', 'edit_details'],
      'action_details': [
        {
          'code': 'create',
          'kind': 'add',
          'label_en': 'Create tasks',
          'label_ar': 'إنشاء مهام',
          'description_en': 'Add a new task to a project or stage.',
          'description_ar': 'إضافة مهمة جديدة داخل مشروع أو مرحلة.',
        },
        {
          'code': 'edit_details',
          'kind': 'edit',
          'label_en': 'Edit task details',
          'label_ar': 'تعديل بيانات المهمة',
          'description_en': 'Change a task’s title, performer and due date.',
          'description_ar': 'تغيير عنوان المهمة والمنفّذ وموعد التسليم.',
        },
      ],
      'denied_actions': [],
      'label_ar': 'عملي',
      'label_en': 'My Work',
      'module_label_ar': 'ورك ستيشن',
      'module_label_en': 'Work Station',
      'module_order': 1,
      'nav_order': 2,
    },
    {
      'section_code': 'work.tasks',
      'module_code': 'work',
      'level': 'hidden',
      'actions': [],
      'action_details': [],
      'denied_actions': [],
      'label_ar': 'المهام',
      'label_en': 'Tasks',
      'module_label_ar': 'ورك ستيشن',
      'module_label_en': 'Work Station',
      'module_order': 1,
      'nav_order': 3,
    },
    {
      'section_code': 'clients.projects',
      'module_code': 'clients',
      'level': 'hidden',
      'actions': [],
      'action_details': [],
      'denied_actions': [],
      'label_ar': 'المشاريع',
      'label_en': 'Projects',
      'module_label_ar': 'مشاريعي',
      'module_label_en': 'My Projects',
      'module_order': 2,
      'nav_order': 1,
    },
    {
      'section_code': 'hr.my_card',
      'module_code': 'people',
      'level': 'self',
      'actions': [],
      'action_details': [],
      'denied_actions': [],
      'label_ar': 'كارتي',
      'label_en': 'My card',
      'module_label_ar': 'الموارد البشرية',
      'module_label_en': 'Human Resources',
      'module_order': 3,
      'nav_order': 1,
    },
    {
      'section_code': 'comm.center',
      'module_code': 'communication',
      'level': 'all',
      'actions': [],
      'action_details': [],
      'denied_actions': [],
      'label_ar': 'مركز التواصل',
      'label_en': 'Communication center',
      'module_label_ar': 'التواصل',
      'module_label_en': 'Communication',
      'module_order': 5,
      'nav_order': 1,
    },
    {
      'section_code': 'finance.invoices',
      'module_code': 'finance',
      'level': 'hidden',
      'actions': [],
      'action_details': [],
      'denied_actions': ['create'],
      'label_ar': 'الفواتير',
      'label_en': 'Invoices',
      'module_label_ar': 'المالية',
      'module_label_en': 'Finance',
      'module_order': 6,
      'nav_order': 1,
    },
  ],
  'denied_actions': [
    {'section_code': 'finance.invoices', 'action': 'create'},
  ],
};

const _grants = {
  'user_id': 4,
  'grants': [
    {
      'department_id': 5,
      'permission_codes': ['add', 'approve', 'delete', 'edit', 'view'],
    },
    {
      'department_id': 6,
      'permission_codes': ['add', 'approve', 'edit', 'view'],
    },
  ],
};

const _cardFields = {
  'user_id': 4,
  'fields': [
    {'field_code': 'profile', 'is_visible': true},
    {'field_code': 'salary', 'is_visible': true},
    {'field_code': 'payroll', 'is_visible': true},
    {'field_code': 'bonuses', 'is_visible': true},
    {'field_code': 'deductions', 'is_visible': true},
    {'field_code': 'advances', 'is_visible': true},
  ],
};

const _financial = {
  'user_id': 4,
  'permission_codes': [],
};

const _clients = {
  'items': [
    {'client_id': 21, 'name': 'Demo Client — عميل تجريبي (Play review)'},
    {'client_id': 22, 'name': 'ابو زين -- ابو عبده'},
    {'client_id': 23, 'name': 'احمد -هشام bloom'},
    {'client_id': 24, 'name': 'احمد خالد - احمد محروس'},
    {'client_id': 25, 'name': 'احمد شلبى - كريم وليد'},
    {'client_id': 26, 'name': 'احمد متولى - محمد عز'},
    {'client_id': 27, 'name': 'احمد محروس'},
    {'client_id': 28, 'name': 'امير شيبه'},
    {'client_id': 29, 'name': 'حبيبه عزيز - عزيز'},
    {'client_id': 30, 'name': 'د/ مني'},
    {'client_id': 31, 'name': 'شادي برايم'},
    {'client_id': 32, 'name': 'عادل - حماده ريسترت'},
    {'client_id': 33, 'name': 'كابتن مصطفى العدوى'},
    {'client_id': 34, 'name': 'محمد البسطويسي'},
    {'client_id': 35, 'name': 'محمود ابو قطه'},
    {'client_id': 36, 'name': 'مصطفي العدوي - انس'},
    {'client_id': 37, 'name': 'مصطفي عاشور'},
    {'client_id': 38, 'name': 'نور slim'},
  ],
};

const _sessions = [
  {
    'session_id': 468,
    'user_id': 1,
    'created_at': '2026-12-20T02:35:14',
    'expires_at': '2026-12-21T02:35:14',
    'revoked_at': null,
    'is_current': true,
  },
  {
    'session_id': 467,
    'user_id': 1,
    'created_at': '2026-12-20T02:35:14',
    'expires_at': '2026-12-21T02:35:14',
    'revoked_at': null,
    'is_current': false,
  },
  {
    'session_id': 466,
    'user_id': 1,
    'created_at': '2026-12-20T02:32:14',
    'expires_at': '2026-12-21T02:32:14',
    'revoked_at': null,
    'is_current': false,
  },
  {
    'session_id': 465,
    'user_id': 1,
    'created_at': '2026-12-19T20:47:00',
    'expires_at': '2026-12-20T20:47:00',
    'revoked_at': null,
    'is_current': false,
  },
];

Map<String, ApiResult> _answers() => {
  '/internal/employees': const ApiResult.ok(_employees),
  '/departments': const ApiResult.ok(_departments),
  '/organizational-roles': const ApiResult.ok(_roles),
  '/service-lines': const ApiResult.ok(_serviceLines),
  '/assignment-exceptions': const ApiResult.ok([]),
  '/audit-events': const ApiResult.ok(_audit),
  '/internal-auth/login-activity': const ApiResult.ok(_activity),
  '/internal/employees/1/account': const ApiResult.ok({
    'user_id': 1,
    'has_credential': true,
    'email': 'admin@example.local',
    'credential_is_active': true,
    'credential_created_at': '2026-09-17T00:00:53',
    'username': null,
  }),
  '/internal/employees/1/sessions': const ApiResult.ok(_sessions),
  '/internal/people': const ApiResult.ok(_employees),
  '/internal/clients': const ApiResult.ok(_clients),
  '/internal/projects': const ApiResult.ok([]),
  '/internal/users/4/section-access': const ApiResult.ok(_sectionAccess),
  '/internal/users/4/department-permissions': const ApiResult.ok(_grants),
  '/internal/users/4/card-fields': const ApiResult.ok(_cardFields),
  '/internal/users/4/financial-permissions': const ApiResult.ok(_financial),
  '/internal/users/1/financial-permissions': const ApiResult.ok({
    'user_id': 1,
    'permission_codes': ['view_finance', 'view_payroll'],
  }),
  '/service-lines/2/department-mappings': const ApiResult.ok([
    {'department_id': 5},
    {'department_id': 7},
  ]),
};

Widget _frame(Widget body) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: true),
  home: Scaffold(backgroundColor: const Color(0xFF080809), body: body),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _loadFonts() async {
  final cairo = FontLoader('Cairo')
    ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
  await cairo.load();
  // The icon face the program ships with: without it every Icon draws as a box
  // in a frame, which is a fact about the harness and not about the page.
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/sandbox/sdk/flutter';
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes().then((bytes) => ByteData.view(bytes.buffer)),
    );
  await icons.load();
  for (final weight in ['Regular', 'Semibold', 'Bold', 'Extrabold', 'Black']) {
    final loader = FontLoader('Segoe UI')
      ..addFont(rootBundle.load('assets/fonts/ProximaNova-$weight.otf'));
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('frame: لوحة التحكم', (tester) async {
    // The web's content column is 1180 wide beside its rail, so the page is
    // rendered at that width: the same cards across, the same proportions.
    tester.view.physicalSize = const Size(1180, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _frame(
        ControlPanelPage(
          api: _Api(_answers()),
          onOpen: (_) {},
          hasScreen: (route) => route == '/control-panel/service-lines',
        ),
      ),
    );
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('control_panel_ar.png'),
    );
  });

  testWidgets('frame: خطوط الخدمة', (tester) async {
    tester.view.physicalSize = const Size(1180, 1250);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_frame(ServiceLinesPage(api: _Api(_answers()))));
    await _settle(tester);
    await tester.tap(find.text('إدارة التخصيصات').first);
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('service_lines_ar.png'),
    );
  });

  testWidgets('frame: المسميات الوظيفية', (tester) async {
    tester.view.physicalSize = const Size(1180, 1750);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_frame(RolesPage(api: _Api(_answers()))));
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('roles_ar.png'),
    );
  });

  testWidgets('frame: الحسابات والأمان', (tester) async {
    tester.view.physicalSize = const Size(1180, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_frame(AccessAccountsPage(api: _Api(_answers()))));
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('access_ar.png'),
    );
  });

  testWidgets('frame: أذونات الوصول, nothing selected', (tester) async {
    tester.view.physicalSize = const Size(1180, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _frame(AccessPermissionsPage(api: _Api(_answers()))),
    );
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('access_permissions_ar.png'),
    );
  });

  testWidgets('frame: أذونات الوصول, one employee', (tester) async {
    tester.view.physicalSize = const Size(1180, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _frame(AccessPermissionsPage(api: _Api(_answers()))),
    );
    await _settle(tester);
    await tester.tap(find.text('DESIGN TEAM'));
    await _settle(tester);
    await tester.tap(find.text('حسن ابو النور'));
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('access_permissions_employee_ar.png'),
    );
  });

  testWidgets('frame: الصلاحيات المالية', (tester) async {
    tester.view.physicalSize = const Size(1180, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _frame(FinancialPermissionsPage(api: _Api(_answers()))),
    );
    // No user loaded: the web's own screenshot of this page is taken before a
    // load, so the frame is taken at the same point - the fourteen codes, all
    // clear - and the two pictures compare the same state.
    await _settle(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('financial_permissions_ar.png'),
    );
  });
}
