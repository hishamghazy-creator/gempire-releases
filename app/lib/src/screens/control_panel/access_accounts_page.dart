// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../hr/hr_data.dart';
import '../hr/hr_widgets.dart';
import 'control_panel_kit_a.dart';

/// الحسابات والأمان: every employee's sign-in account and the sessions open
/// against it, built the way the web's `/access` builds it.
///
/// The rows are `GET /internal/employees` joined to
/// `GET /internal-auth/login-activity` on the user id, so the last sign-in, the
/// count and "داخل دلوقتي" are the server's own figures. The panel behind one
/// row reads `/internal/employees/{id}/account` and
/// `/internal/employees/{id}/sessions`, resets a password with
/// `POST /internal/employees/{id}/account/reset-password {new_password}` and
/// ends one session with `POST /internal/employees/{id}/sessions/{sid}/revoke`.
class AccessAccountsPage extends StatefulWidget {
  const AccessAccountsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<AccessAccountsPage> createState() => _AccessAccountsPageState();
}

/// One line of `GET /internal-auth/login-activity`.
class _LoginActivity {
  const _LoginActivity({
    required this.userId,
    required this.email,
    required this.lastLoginAt,
    required this.total,
    required this.last7,
    required this.openSession,
  });

  final int userId;
  final String email;
  final String? lastLoginAt;
  final int total;
  final int last7;
  final bool openSession;

  static _LoginActivity fromJson(Object? json) {
    final map = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
    final last = '${map['last_login_at'] ?? ''}';
    return _LoginActivity(
      userId: map['user_id'] is int ? map['user_id'] as int : 0,
      email: '${map['email'] ?? ''}',
      lastLoginAt: last.isEmpty ? null : last,
      total: map['logins_total'] is int ? map['logins_total'] as int : 0,
      last7: map['logins_last_7_days'] is int ? map['logins_last_7_days'] as int : 0,
      openSession: map['has_open_session'] == true,
    );
  }
}

class _Account {
  const _Account({
    required this.hasCredential,
    required this.email,
    required this.username,
    required this.active,
    required this.createdAt,
  });

  final bool hasCredential;
  final String email;
  final String? username;
  final bool active;
  final String? createdAt;

  static _Account fromJson(Object? json) {
    final map = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
    final created = '${map['credential_created_at'] ?? ''}';
    final username = '${map['username'] ?? ''}';
    return _Account(
      hasCredential: map['has_credential'] == true,
      email: '${map['email'] ?? ''}',
      username: username.isEmpty ? null : username,
      active: map['credential_is_active'] == true,
      createdAt: created.isEmpty ? null : created,
    );
  }
}

/// One line of `GET /internal/employees/{id}/sessions`.
class _Session {
  const _Session({
    required this.id,
    required this.createdAt,
    required this.expiresAt,
    required this.revoked,
    required this.current,
  });

  final int id;
  final String createdAt;
  final String expiresAt;
  final bool revoked;
  final bool current;

  static _Session? fromJson(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, dynamic>();
    final id = map['session_id'];
    if (id is! int) return null;
    return _Session(
      id: id,
      createdAt: '${map['created_at'] ?? ''}',
      expiresAt: '${map['expires_at'] ?? ''}',
      revoked: map['revoked_at'] != null,
      current: map['is_current'] == true,
    );
  }
}

class _AccessAccountsPageState extends State<AccessAccountsPage> {
  final _search = TextEditingController();
  final _newPassword = TextEditingController();
  bool _loading = true;
  String? _note;
  List<EmployeeRow>? _employees;
  List<DepartmentRow> _departments = const [];
  Map<int, _LoginActivity> _activity = const {};

  int? _open;
  _Account? _account;
  List<_Session>? _sessions;
  bool _panelLoading = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() {
      if (mounted) setState(() {});
    });
    // The reset button only becomes usable once there is something to set, so
    // the panel has to redraw on every keystroke in that field.
    _newPassword.addListener(() {
      if (mounted) setState(() {});
    });
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant AccessAccountsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) unawaited(_load());
  }

  @override
  void dispose() {
    _search.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      widget.api.get('/internal/employees'),
      widget.api.get('/departments'),
      widget.api.get('/internal-auth/login-activity'),
    ]);
    if (!mounted) return;
    final employees = results[0];
    final departments = results[1];
    final activity = results[2];
    setState(() {
      final items = employees.map?['items'];
      _employees = items is List
          ? [for (final row in items) EmployeeRow.fromJson(row)]
          : null;
      _departments = departments.list == null
          ? const []
          : [for (final row in departments.list!) DepartmentRow.fromJson(row)];
      _activity = {
        for (final row in activity.list ?? const [])
          if (row is Map && row['user_id'] is int)
            row['user_id'] as int: _LoginActivity.fromJson(row),
      };
      _loading = false;
      if (!employees.ok) {
        _note = cpFailure(
          employees,
          'الحسابات',
          rtl: Directionality.of(context) == TextDirection.rtl,
        );
      }
    });
  }

  Future<void> _openAccount(int userId) async {
    setState(() {
      _open = userId;
      _account = null;
      _sessions = null;
      _panelLoading = true;
      _note = null;
      _newPassword.clear();
    });
    final results = await Future.wait([
      widget.api.get('/internal/employees/$userId/account'),
      widget.api.get('/internal/employees/$userId/sessions'),
    ]);
    if (!mounted || _open != userId) return;
    final account = results[0];
    final sessions = results[1];
    setState(() {
      _panelLoading = false;
      _account = account.ok ? _Account.fromJson(account.json) : null;
      _sessions = sessions.list == null
          ? null
          : [
              for (final row in sessions.list!)
                if (_Session.fromJson(row) != null) _Session.fromJson(row)!,
            ];
    });
  }

  Future<void> _resetPassword(int userId, String Function(String, String) t) async {
    final password = _newPassword.text;
    if (password.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final result = await widget.api.post(
      '/internal/employees/$userId/account/reset-password',
      body: {'new_password': password},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = result.ok
          ? t(
              'تم تغيير كلمة المرور. كل جلسات الموظف اتقفلت.',
              'Password reset. All of this employee’s sessions were revoked.',
            )
          : cpFailure(
              result,
              t('كلمة المرور', 'the password'),
              rtl: Directionality.of(context) == TextDirection.rtl,
            );
    });
    if (result.ok) {
      _newPassword.clear();
      await _openAccount(userId);
    }
  }

  Future<void> _revoke(int userId, _Session session, String Function(String, String) t) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final result = await widget.api.post(
      '/internal/employees/$userId/sessions/${session.id}/revoke',
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = result.ok
          ? t('تم إنهاء الجلسة.', 'Session ended.')
          : cpFailure(
              result,
              t('الجلسة', 'the session'),
              rtl: Directionality.of(context) == TextDirection.rtl,
            );
    });
    if (result.ok) await _openAccount(userId);
  }

  String _departmentName(int? id, String Function(String, String) t) {
    if (id == null) return t('بدون قسم', 'No department');
    for (final department in _departments) {
      if (department.id == id) return department.name;
    }
    return t('بدون قسم', 'No department');
  }

  String _loginLine(_LoginActivity? activity, String Function(String, String) t, bool rtl) {
    if (activity == null || activity.lastLoginAt == null) {
      return t('لم يدخل أبدًا', 'Never signed in');
    }
    final parts = <String>[
      '${t('آخر دخول', 'Last sign-in')}: ${cpWhen(activity.lastLoginAt, rtl)}',
      if (activity.openSession) t('داخل دلوقتي', 'Signed in now'),
      t(
        '${activity.total} مرة دخول (آخر 7 أيام: ${activity.last7})',
        '${activity.total} sign-ins (last 7 days: ${activity.last7})',
      ),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final employees = _employees;
    final query = _search.text.trim().toLowerCase();
    final rows = employees == null
        ? null
        : [
            for (final employee in employees)
              if (query.isEmpty || employee.name.toLowerCase().contains(query))
                employee,
          ];

    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
        eyebrow: t('لوحة التحكم', 'Control Panel'),
        title: t('الحسابات والأمان', 'Accounts and Security'),
        description: t(
          'حسابات الدخول وجلسات الدخول النشطة لكل موظف. الصلاحيات تُدار من صلاحيات الوصول.',
          'Sign-in accounts and the active sign-in sessions for every employee. Permissions are managed in access permissions.',
        ),
        refreshLabel: _loading ? t('جارٍ التحديث...', 'Refreshing...') : t('تحديث', 'Refresh'),
        onRefresh: _loading ? null : () => unawaited(_load()),
        children: [
          if (_note != null) ...[
            HrNote(_note!, color: DesktopTokens.accent),
            const SizedBox(height: DesktopTokens.space16),
          ],
          FinancePanel(
            eyebrow: t('الموظفون', 'Employees'),
            title: t('الدخول والجلسات', 'Sign-in and sessions'),
            trailing: FinanceCountChip(
              '${t('الإجمالي', 'Total')} ${employees?.length ?? 0}',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CpField(
                  label: t('البحث بالاسم...', 'Search by name...'),
                  controller: _search,
                ),
                const SizedBox(height: DesktopTokens.space16),
                if (_loading && rows == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: CircularProgressIndicator(color: DesktopTokens.accent),
                    ),
                  )
                else if (rows == null)
                  HrEmpty(t('تعذّر تحميل الحسابات.', 'Could not load the accounts.'))
                else if (rows.isEmpty)
                  FinanceEmptyState(
                    eyebrow: t('لا نتائج', 'No results'),
                    title: t('مفيش موظف بالاسم ده', 'No employee by that name'),
                    description: t(
                      'جرّب جزء من الاسم.',
                      'Try part of the name.',
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(DesktopTokens.column),
                      // The web's rows carry two lines in the sign-in column,
                      // so they are taller than the framework's default row.
                      dataRowMinHeight: 64,
                      dataRowMaxHeight: 88,
                      columnSpacing: 12,
                      columns: [
                        DataColumn(label: CpWide(Text(t('الموظف', 'Employee')), width: 190)),
                        DataColumn(
                          label: CpWide(
                            Text(t('القسم', 'Department')),
                            width: 120,
                          ),
                        ),
                        DataColumn(label: Text(t('تسجيل الدخول', 'Sign-in'))),
                        DataColumn(label: Text(t('المسؤول التقني', 'Technical admin'))),
                        DataColumn(label: Text(t('', ''))),
                      ],
                      rows: [
                        for (final employee in rows)
                          DataRow(
                            cells: [
                              DataCell(
                                CpWide(
                                  Text(
                                    employee.name,
                                    style: const TextStyle(
                                      color: DesktopTokens.ink,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              DataCell(
                                CpWide(
                                  Text(_departmentName(employee.departmentId, t)),
                                  width: 120,
                                ),
                              ),
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 240),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _activity[employee.userId]?.email ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: DesktopTokens.accent,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _loginLine(_activity[employee.userId], t, rtl),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: DesktopTokens.meta,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              DataCell(
                                employee.isAdmin
                                    ? HrPill(
                                        t('نعم', 'Yes'),
                                        color: DesktopTokens.accent,
                                      )
                                    : const Text(
                                        '—',
                                        style: TextStyle(color: DesktopTokens.meta),
                                      ),
                              ),
                              DataCell(
                                FinanceButton(
                                  label: t('الحساب والأمان', 'Account and security'),
                                  onPressed: () => unawaited(_openAccount(employee.userId)),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (_open != null) ...[
            const SizedBox(height: DesktopTokens.space20),
            FinancePanel(
              eyebrow: t('الأمان', 'Security'),
              title: t('حساب الدخول', 'Sign-in account'),
              trailing: FinanceButton(
                label: t('إغلاق', 'Close'),
                onPressed: () => setState(() {
                  _open = null;
                  _account = null;
                  _sessions = null;
                }),
              ),
              child: _panelLoading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: CircularProgressIndicator(color: DesktopTokens.accent),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _accountLine(t, rtl),
                          style: const TextStyle(
                            color: DesktopTokens.ink,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: DesktopTokens.space8),
                        HrNote(
                          t(
                            'حساب الدخول يتبع حالة الموظف (نشط / غير نشط): إيقاف الموظف من الموارد البشرية يوقف دخوله أيضًا.',
                            'The sign-in account follows the employee’s state (active / inactive): deactivating the employee in human resources stops the sign-in too.',
                          ),
                        ),
                        const SizedBox(height: DesktopTokens.space20),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: CpField(
                                label: t('كلمة مرور جديدة', 'New password'),
                                controller: _newPassword,
                              ),
                            ),
                            const SizedBox(width: DesktopTokens.space12),
                            FinanceButton(
                              label: t('إعادة تعيين كلمة المرور', 'Reset password'),
                              onPressed: _busy || _newPassword.text.isEmpty
                                  ? null
                                  : () => unawaited(_resetPassword(_open!, t)),
                            ),
                          ],
                        ),
                        const SizedBox(height: DesktopTokens.space24),
                        HrSectionHeading(t('الجلسات النشطة', 'Active sessions')),
                        const SizedBox(height: DesktopTokens.space12),
                        ..._sessionRows(t, rtl),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  String _accountLine(String Function(String, String) t, bool rtl) {
    final account = _account;
    if (account == null) return t('تعذّر تحميل حساب الدخول.', 'Could not load the sign-in account.');
    if (!account.hasCredential) {
      return t('مفيش حساب دخول للموظف ده.', 'This employee has no sign-in account.');
    }
    final parts = <String>[
      account.username ?? account.email,
      account.active ? t('نشط', 'Active') : t('موقوف', 'Suspended'),
      if (account.createdAt != null)
        '${t('تم التجهيز', 'Set up')} ${cpWhen(account.createdAt, rtl).split('،').first}',
    ];
    return parts.join(' · ');
  }

  List<Widget> _sessionRows(String Function(String, String) t, bool rtl) {
    final sessions = _sessions;
    if (sessions == null) {
      return [HrEmpty(t('تعذّر تحميل الجلسات.', 'Could not load the sessions.'))];
    }
    if (sessions.isEmpty) {
      return [HrEmpty(t('مفيش جلسات مسجّلة للموظف ده.', 'No sessions recorded for this employee.'))];
    }
    return [
      for (final session in sessions)
        Padding(
          padding: const EdgeInsets.only(bottom: DesktopTokens.space8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${t('تسجيل الدخول', 'Signed in')} ${cpWhen(session.createdAt, rtl)} · '
                  '${t('تنتهي', 'expires')} ${cpWhen(session.expiresAt, rtl)}',
                  style: const TextStyle(
                    color: DesktopTokens.secondary,
                    fontSize: 13,
                  ),
                ),
              ),
              if (session.revoked)
                HrPill(
                  t('تم تسجيل الخروج', 'Signed out'),
                  color: DesktopTokens.meta,
                )
              else if (session.current)
                HrPill(
                  t('الجهاز ده', 'This device'),
                  color: DesktopTokens.accent,
                )
              else
                FinanceButton(
                  label: t('إنهاء الجلسة', 'End session'),
                  onPressed: _busy ? null : () => unawaited(_revoke(_open!, session, t)),
                ),
            ],
          ),
        ),
    ];
  }
}
