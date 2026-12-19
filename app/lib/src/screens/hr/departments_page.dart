// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import 'hr_data.dart';
import 'hr_widgets.dart';

/// The departments and the roles that hang off them, read from the same two
/// endpoints the web reads.
///
/// The web's two write actions on this page - add a department, deactivate one
/// - are not here: their payloads are not part of what this client knows, and a
/// button that guesses a body is worse than a page that says what it is. The
/// table, the parent, the head, the state and the role count are the page's
/// reading half, and they are all here.
class DepartmentsPage extends StatefulWidget {
  const DepartmentsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<DepartmentsPage> createState() => _DepartmentsPageState();
}

class _DepartmentsPageState extends State<DepartmentsPage> {
  List<DepartmentRow>? _departments;
  Map<int, String> _people = const {};
  int? _roles;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      widget.api.get('/departments'),
      widget.api.get('/internal/people', query: const {'page_size': '500'}),
      widget.api.get('/organizational-roles'),
    ]);
    if (!mounted) return;
    final departments = results[0];
    final people = results[1];
    final roles = results[2];
    setState(() {
      _departments = departments.ok && departments.list != null
          ? [for (final row in departments.list!) DepartmentRow.fromJson(row)]
          : null;
      final items = people.map?['items'];
      _people = items is List
          ? {
              for (final row in items)
                if (row is Map && row['user_id'] is int)
                  row['user_id'] as int: '${row['name'] ?? ''}',
            }
          : const {};
      _roles = roles.list?.length;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final departments = _departments;
    final names = {for (final d in departments ?? const <DepartmentRow>[]) d.id: d.name};

    // The shell mounts a page body without a Material ancestor of its own,
    // and a field without one asserts. The page owns its surface.
    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
      eyebrow: t('الموارد البشرية', 'Human Resources'),
      title: t('الأقسام والأدوار', 'Departments and roles'),
      description: t(
        'الأقسام قابلة للتعديل من النظام. القسم غير النشط مايستقبلش تكليفات جديدة، لكن سجله وموظفيه وأثر التدقيق بتفضل زي ما هي.',
        'Departments are edited in the system. An inactive department takes no new assignments; its record, people and audit trail stay.',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: () => unawaited(_load()),
      descriptionLines: 2,
      children: [
        if (_loading && departments == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: DesktopTokens.accent),
            ),
          )
        else ...[
          HrSectionHeading(
            t('الأقسام', 'Departments'),
            trailing: Text(
              '${t('الإجمالي', 'Total')} ${departments?.length ?? 0}',
              style: const TextStyle(
                color: DesktopTokens.meta,
                fontSize: 13,
              ),
            ),
          ),
          HrPanel(
            padding: const EdgeInsets.symmetric(
              horizontal: DesktopTokens.space24,
              vertical: DesktopTokens.space12,
            ),
            child: (departments == null || departments.isEmpty)
                ? HrEmpty(t('مفيش أقسام.', 'No departments.'))
                : Column(
                    children: [
                      for (final department in departments)
                        HrRow(
                          title: department.name,
                          subtitle: department.parentId == null
                              ? t('المستوى الأعلى', 'Top level')
                              : '${t('الأصل', 'Parent')}: '
                                    '${names[department.parentId] ?? department.parentId}'
                                    ' · ${t('الرئيس', 'Head')}: '
                                    '${department.headUserId == null ? t('غير مُسند', 'unassigned') : (_people[department.headUserId] ?? department.headUserId)}',
                          trailing:
                              '${department.roles.length} ${t('أدوار', 'roles')}',
                          pill: HrPill(
                            department.isActive
                                ? t('نشط', 'active')
                                : t('غير نشط', 'inactive'),
                            color: department.isActive
                                ? DesktopTokens.success
                                : DesktopTokens.danger,
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: DesktopTokens.space32),
          HrSectionHeading(
            t('الأدوار', 'Roles'),
            trailing: Text(
              '${t('الإجمالي', 'Total')} ${_roles ?? 0}',
              style: const TextStyle(
                color: DesktopTokens.meta,
                fontSize: 13,
              ),
            ),
          ),
          HrPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HrNote(
                  t(
                    'المالك ← مدير العمليات ← منسق العمليات ← مدير الحساب ← قائد الفريق ← عضو الفريق (المخطط §2.1). لا يوجد مستوى «الإدارة العليا». المسؤول التقني وحده يمكنه تغيير هذا التعيين.',
                    'Owner ← operations manager ← operations coordinator ← account manager ← team leader ← team member. Only the technical administrator can change the chain.',
                  ),
                ),
                const SizedBox(height: DesktopTokens.space16),
                for (final department in departments ?? const <DepartmentRow>[])
                  if (department.roles.isNotEmpty)
                    HrRow(
                      title: department.name,
                      subtitle: department.roles
                          .map((role) => role.name)
                          .join(' · '),
                      trailing: '${department.roles.length}',
                    ),
              ],
            ),
          ),
        ],
      ],
      ),
    );
  }
}
