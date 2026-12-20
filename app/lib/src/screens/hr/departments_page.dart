// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';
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

  /// True when the last read never left this PC. Departments are not one of
  /// the types the engine carries, so the screen says the data is not on this
  /// machine rather than "no departments".
  bool _offline = false;

  // The three writes the web has on this page and this one did not: add a
  // department, switch one off, and name a role's approved level.
  bool _showAdd = false;
  bool _saving = false;
  String? _message;
  final _newName = TextEditingController();
  final Map<int, String> _roleTiers = {};
  final Map<int, String> _roleNames = {};
  final Map<int, int?> _roleDepartments = {};
  List<int> _roleOrder = const [];
  int? _busyRoleId;

  /// The six approved levels, in the web's own order and spelling. They are the
  /// server's own codes, which is what the web's picker shows.
  static const _tiers = [
    'owner',
    'operations_manager',
    'operations_coordinator',
    'account_manager',
    'team_leader',
    'team_member',
  ];

  @override
  void initState() {
    super.initState();
    // The save button waits for a name; it has to redraw as the name is typed.
    _newName.addListener(_onNameChanged);
    unawaited(_load());
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _newName.removeListener(_onNameChanged);
    _newName.dispose();
    super.dispose();
  }

  /// Adding a department: the web's own request carries the name and nothing
  /// else (`DepartmentCreateRequest`), so the form asks for the name.
  Future<void> _addDepartment() async {
    final name = _newName.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    final result = await widget.api.post(
      '/departments',
      body: {'department_name': name},
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _message = result.kind == ApiResultKind.ok
          ? t2('تمت إضافة القسم.', 'Department added.')
          : t2(
              'تعذّر إضافة القسم. جرّب تاني.',
              'The department could not be added. Try again.',
            );
      if (result.kind == ApiResultKind.ok) {
        _newName.clear();
        _showAdd = false;
      }
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  /// Switching a department off. Its record, its people and its audit trail
  /// stay; it stops taking new assignments.
  Future<void> _disableDepartment(DepartmentRow department) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    final result = await widget.api.patch(
      '/departments/${department.id}/status',
      body: {'status': 'inactive'},
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _message = result.kind == ApiResultKind.ok
          ? t2('تم تعطيل القسم.', 'Department disabled.')
          : t2(
              'تعذّر تعطيل القسم. جرّب تاني.',
              'The department could not be disabled. Try again.',
            );
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  /// Naming a role's approved level - the web's «المستوى المعتمد» picker.
  Future<void> _setRoleTier(int roleId, String tier) async {
    if (_busyRoleId != null) return;
    setState(() {
      _busyRoleId = roleId;
      _message = null;
    });
    final result = await widget.api.patch(
      '/organizational-roles/$roleId/canonical-tier',
      body: {'canonical_tier': tier},
    );
    if (!mounted) return;
    setState(() {
      _busyRoleId = null;
      if (result.kind == ApiResultKind.ok) {
        _roleTiers[roleId] = tier;
      } else {
        _message = t2(
          'تعذّر تغيير المستوى. جرّب تاني.',
          'The level could not be changed. Try again.',
        );
      }
    });
  }

  String t2(String ar, String en) =>
      Directionality.of(context) == TextDirection.rtl ? ar : en;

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
      _offline = departments.kind == ApiResultKind.offline;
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
      _roleTiers.clear();
      _roleNames.clear();
      _roleDepartments.clear();
      final order = <int>[];
      for (final row in roles.list ?? const []) {
        if (row is Map) {
          final id = row['role_id'];
          if (id is int) {
            order.add(id);
            _roleNames[id] = '${row['role_name'] ?? ''}';
            final tier = row['canonical_tier'];
            if (tier is String && tier.isNotEmpty) _roleTiers[id] = tier;
            final departmentId = row['department_id'];
            _roleDepartments[id] = departmentId is int ? departmentId : null;
          }
        }
      }
      _roleOrder = order;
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
      // The workspace paints the ground (canvas plus the web's two glows);
      // this Material exists to give fields an ancestor, not to fill.
      color: Colors.transparent,
      child: FinancePageBody(
      eyebrow: t('الموارد البشرية', 'Human Resources'),
      title: t('الأقسام والأدوار', 'Departments and roles'),
      description: t(
        'الأقسام قابلة للتعديل من النظام. القسم غير النشط مايستقبلش تكليفات جديدة، لكن سجله وموظفيه وأثر التدقيق بتفضل زي ما هي.',
        'Departments are edited in the system. An inactive department takes no new assignments; its record, people and audit trail stay.',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: () => unawaited(_load()),
      headingAction: FinanceButton(
        label: t('+ إضافة قسم', '+ Add department'),
        onPressed: () => setState(() {
          _showAdd = !_showAdd;
          _message = null;
        }),
      ),
      descriptionLines: 2,
      children: [
        if (_message != null) ...[
          Text(
            _message!,
            style: const TextStyle(
              fontSize: 13,
              color: DesktopTokens.accent,
            ),
          ),
          const SizedBox(height: DesktopTokens.space16),
        ],
        if (_showAdd) ...[
          HrPanel(
            title: t('قسم جديد', 'New department'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: FinanceField(
                    label: t('اسم القسم', 'Department name'),
                    controller: _newName,
                  ),
                ),
                const SizedBox(width: DesktopTokens.space12),
                HrGoldButton(
                  label: _saving
                      ? t('جارٍ الحفظ...', 'Saving...')
                      : t('حفظ', 'Save'),
                  onPressed: _newName.text.trim().isEmpty || _saving
                      ? null
                      : _addDepartment,
                ),
              ],
            ),
          ),
          const SizedBox(height: DesktopTokens.space24),
        ],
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
            trailing: _offline
                // A total of zero with no line is a zero nobody counted.
                ? null
                : Text(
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
            child: _offline && (departments == null || departments.isEmpty)
                // Departments are not a type the sync engine carries, so with
                // no line there is nothing here and nothing to come: "no
                // departments" would be a claim about the company.
                ? OfflineEmptyBody(arabic: rtl, kind: OfflineClass.notCarried)
                : (departments == null || departments.isEmpty)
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
                          trailingWidget: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${department.roles.length} ${t('أدوار', 'roles')}',
                                style: const TextStyle(
                                  color: DesktopTokens.secondary,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(width: DesktopTokens.space12),
                              HrPill(
                                department.isActive
                                    ? t('نشط', 'active')
                                    : t('غير نشط', 'inactive'),
                                color: department.isActive
                                    ? DesktopTokens.success
                                    : DesktopTokens.danger,
                              ),
                              if (department.isActive) ...[
                                const SizedBox(width: DesktopTokens.space12),
                                FinanceButton(
                                  label: t('تعطيل', 'Disable'),
                                  onPressed: _saving
                                      ? null
                                      : () => _disableDepartment(department),
                                ),
                              ],
                            ],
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
                for (final roleId in _roleOrder)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _roleNames[roleId] ?? '',
                                style: const TextStyle(
                                  color: DesktopTokens.ink,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _roleDepartments[roleId] == null
                                    ? t('بدون قسم', 'No department')
                                    : (names[_roleDepartments[roleId]] ??
                                          '${_roleDepartments[roleId]}'),
                                style: const TextStyle(
                                  color: DesktopTokens.meta,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: DesktopTokens.space16),
                        SizedBox(
                          width: 240,
                          child: HrSelect(
                            label: t('المستوى المعتمد', 'Approved level'),
                            keyValue: 'role-tier-$roleId',
                            value: _roleTiers[roleId],
                            hint: t('غير مطابَق', 'Unmatched'),
                            enabled: _busyRoleId == null,
                            options: [
                              for (final tier in _tiers)
                                (value: tier, label: tier),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              unawaited(_setRoleTier(roleId, value));
                            },
                          ),
                        ),
                      ],
                    ),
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
