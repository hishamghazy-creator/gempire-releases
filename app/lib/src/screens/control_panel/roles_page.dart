// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../hr/hr_data.dart';
import '../hr/hr_widgets.dart';
import 'control_panel_kit_a.dart';

/// المسميات الوظيفية: the organizational roles, built the way the web's
/// `/control-panel/roles` builds them.
///
/// `GET /organizational-roles` (with the web's own `search`), `POST` to create
/// one and `DELETE /organizational-roles/{id}` to remove it. The department
/// picker is the server's own department list, not a copy of it.
class RolesPage extends StatefulWidget {
  const RolesPage({super.key, required this.api});

  final PageApi api;

  @override
  State<RolesPage> createState() => _RolesPageState();
}

class _Role {
  const _Role({
    required this.id,
    required this.name,
    required this.departmentId,
    required this.authority,
  });

  final int id;
  final String name;
  final int? departmentId;
  final String authority;

  static _Role fromJson(Object? json) {
    final map = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
    return _Role(
      id: map['role_id'] is int ? map['role_id'] as int : 0,
      name: '${map['role_name'] ?? ''}',
      departmentId: map['department_id'] is int ? map['department_id'] as int : null,
      authority: '${map['decision_authority_summary'] ?? ''}',
    );
  }
}

class _RolesPageState extends State<RolesPage> {
  final _name = TextEditingController();
  final _authority = TextEditingController();
  final _search = TextEditingController();
  String? _departmentId;
  bool _loading = true;
  bool _saving = false;
  String? _note;
  List<_Role>? _roles;
  List<DepartmentRow> _departments = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant RolesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) unawaited(_load());
  }

  @override
  void dispose() {
    _name.dispose();
    _authority.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final search = _search.text.trim();
    final results = await Future.wait([
      widget.api.get(
        '/organizational-roles',
        query: search.isEmpty ? const {} : {'search': search},
      ),
      widget.api.get('/departments'),
    ]);
    if (!mounted) return;
    final roles = results[0];
    final departments = results[1];
    setState(() {
      _roles = roles.list == null
          ? null
          : [for (final row in roles.list!) _Role.fromJson(row)];
      _departments = departments.list == null
          ? const []
          : [for (final row in departments.list!) DepartmentRow.fromJson(row)];
      _loading = false;
      if (!roles.ok) _note = cpFailure(roles, 'الأدوار', rtl: Directionality.of(context) == TextDirection.rtl);
    });
  }

  Future<void> _create(String Function(String, String) t) async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final result = await widget.api.post(
      '/organizational-roles',
      body: {
        'role_name': name,
        'department_id': _departmentId == null ? null : int.tryParse(_departmentId!),
        'decision_authority_summary': _authority.text.trim(),
      },
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = result.ok
          ? t('تم إنشاء الدور.', 'Role created.')
          : cpFailure(result, t('الدور', 'the role'), rtl: Directionality.of(context) == TextDirection.rtl);
    });
    if (result.ok) {
      _name.clear();
      _authority.clear();
      await _load();
    }
  }

  Future<void> _delete(_Role role, String Function(String, String) t) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final result = await widget.api.delete('/organizational-roles/${role.id}');
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = result.ok
          ? t('تم حذف الدور.', 'Role deleted.')
          : cpFailure(result, t('الدور', 'the role'), rtl: Directionality.of(context) == TextDirection.rtl);
    });
    if (result.ok) await _load();
  }

  String _departmentName(int? id, String Function(String, String) t) {
    if (id == null) return 'Unassigned';
    for (final department in _departments) {
      if (department.id == id) return department.name;
    }
    return t('بدون قسم', 'Unassigned');
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final roles = _roles;

    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
        eyebrow: t('لوحة التحكم', 'Control Panel'),
        title: t('المسميات الوظيفية', 'Job Titles'),
        description: t(
          'الوظائف التي يمكن أن يشغلها الأشخاص. ضع الشخص في وظيفة من صفحة الموظف.',
          'The jobs a person can hold. Put a person in a job from the employee page.',
        ),
        refreshLabel: _loading ? t('جارٍ التحديث...', 'Refreshing...') : t('تحديث', 'Refresh'),
        onRefresh: _loading ? null : () => unawaited(_load()),
        children: [
          if (_note != null) ...[
            HrNote(_note!, color: DesktopTokens.accent),
            const SizedBox(height: DesktopTokens.space16),
          ],
          FinancePanel(
            eyebrow: t('جديد', 'New'),
            title: t('إضافة دور تنظيمي', 'Add an organizational role'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t(
                    'ينشئ وظيفة يمكن وضع شخص فيها.',
                    'Creates a job a person can be placed in.',
                  ),
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 13.5,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: DesktopTokens.space20),
                CpField(
                  label: t('اسم الدور', 'Role name'),
                  hint: t(
                    'مثال: مصمم أول، مدير حساب...',
                    'For example: senior designer, account manager...',
                  ),
                  controller: _name,
                ),
                const SizedBox(height: DesktopTokens.space16),
                HrSelect(
                  label: t('القسم', 'Department'),
                  keyValue: 'role-department',
                  value: _departmentId,
                  hint: t('غير مُسند', 'Unassigned'),
                  options: [
                    for (final department in _departments)
                      (value: '${department.id}', label: department.name),
                  ],
                  onChanged: (value) => setState(() => _departmentId = value),
                ),
                const SizedBox(height: DesktopTokens.space16),
                CpField(
                  label: t('صلاحية اتخاذ القرار', 'Decision authority'),
                  hint: t(
                    'ما يمكن لهذا الدور تقريره/اعتماده',
                    'What this role can decide or approve',
                  ),
                  controller: _authority,
                ),
                const SizedBox(height: DesktopTokens.space20),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FinanceButton(
                    label: _saving ? t('جارٍ الحفظ...', 'Saving...') : t('إنشاء دور', 'Create role'),
                    onPressed: _saving ? null : () => unawaited(_create(t)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          FinancePanel(
            eyebrow: t('بحث', 'Search'),
            title: t('البحث باسم الدور', 'Search by role name'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: CpField(
                        label: t('اسم الدور', 'Role name'),
                        controller: _search,
                        onSubmitted: (_) => unawaited(_load()),
                      ),
                    ),
                    const SizedBox(width: DesktopTokens.space12),
                    FinanceButton(
                      label: t('بحث', 'Search'),
                      onPressed: _loading ? null : () => unawaited(_load()),
                    ),
                  ],
                ),
                const SizedBox(height: DesktopTokens.space12),
                Text(
                  t(
                    'عرض حتى 50 دورًا مطابقًا. ابحث بالاسم للعثور على دور معيّن — هذا الجدول لا يعرض كل الأدوار في النظام دفعة واحدة.',
                    'Showing up to 50 matching roles. Search by name to find a particular one — this table does not list every role in the system at once.',
                  ),
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 13,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          FinanceSurface(
            child: _loading && roles == null
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: CircularProgressIndicator(color: DesktopTokens.accent),
                    ),
                  )
                : roles == null
                ? HrEmpty(t('تعذّر تحميل الأدوار.', 'Could not load the roles.'))
                : roles.isEmpty
                ? FinanceEmptyState(
                    eyebrow: t('لا نتائج', 'No results'),
                    title: t('مفيش أدوار مطابقة', 'No matching roles'),
                    description: t(
                      'جرّب كلمة تانية في البحث، أو أضف دورًا جديدًا من الفورم اللي فوق.',
                      'Try another word, or add a new role with the form above.',
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(DesktopTokens.column),
                      columns: [
                        DataColumn(label: Text(t('الدور', 'Role'))),
                        DataColumn(label: Text(t('القسم', 'Department'))),
                        DataColumn(label: Text(t('', ''))),
                      ],
                      rows: [
                        for (final role in roles)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  role.name,
                                  style: const TextStyle(
                                    color: DesktopTokens.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  _departmentName(role.departmentId, t),
                                  style: const TextStyle(
                                    color: DesktopTokens.secondary,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              DataCell(
                                FinanceButton(
                                  label: t('حذف', 'Delete'),
                                  onPressed: _saving
                                      ? null
                                      : () => unawaited(_delete(role, t)),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
