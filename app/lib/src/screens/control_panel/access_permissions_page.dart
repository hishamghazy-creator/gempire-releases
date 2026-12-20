// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../hr/hr_data.dart';
import '../hr/hr_widgets.dart';
import 'control_panel_kit_a.dart';

/// أذونات الوصول: the one place that decides what every employee and every
/// client sees and does, built the way the web's
/// `/control-panel/access-permissions` builds it.
///
/// The picker is the server's own directory (`GET /internal/people` and
/// `GET /departments`), and one employee's page is the four answers the web
/// reads for the same person:
/// `/internal/users/{id}/section-access`, `/department-permissions`,
/// `/card-fields` and `/financial-permissions`. Saving writes the same four
/// back with the bodies the server's schema accepts.
class AccessPermissionsPage extends StatefulWidget {
  const AccessPermissionsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<AccessPermissionsPage> createState() => _AccessPermissionsPageState();
}

/// The levels the server names, with the web's own four words.
const _levels = <String, (String, String)>{
  'hidden': ('مخفي', 'Hidden'),
  'self': ('ملفه فقط', 'Their file only'),
  'department': ('قسمه فقط', 'Their department only'),
  'all': ('وصول كامل', 'Full access'),
};

/// The five department actions, with the words the web's matrix uses.
const _deptActionAr = <String, String>{
  'view': 'عرض',
  'add': 'إضافة',
  'edit': 'تعديل',
  'delete': 'حذف',
  'approve': 'اعتماد',
};

const _deptActions = <String, (String, String)>{
  'view': ('View', 'View'),
  'add': ('Add', 'Add'),
  'edit': ('Edit', 'Edit'),
  'delete': ('Delete', 'Delete'),
  'approve': ('Approve', 'Approve'),
};

/// The six employee-card fields, with the web's own Arabic.
const _cardFieldLabels = <String, (String, String)>{
  'profile': ('بيانات الوظيفة (المسمى والدور)', 'Job data (title and role)'),
  'salary': ('الراتب الحالي', 'Current salary'),
  'payroll': ('كشوف الرواتب', 'Payslips'),
  'bonuses': ('المكافآت', 'Bonuses'),
  'deductions': ('الخصومات', 'Deductions'),
  'advances': ('السُلف', 'Advances'),
};

const _financialCodes = <String>[
  'view_finance',
  'create_invoice',
  'issue_invoice',
  'record_payment',
  'allocate_payment',
  'approve_adjustment',
  'approve_expense',
  'view_payroll',
  'create_payroll',
  'approve_payroll',
  'record_payroll_payment',
  'manage_financial_period',
  'view_profitability',
  'export_financial_reports',
];

class _ActionDetail {
  const _ActionDetail({
    required this.code,
    required this.labelAr,
    required this.labelEn,
    required this.descriptionAr,
    required this.descriptionEn,
  });

  final String code;
  final String labelAr;
  final String labelEn;
  final String descriptionAr;
  final String descriptionEn;
}

class _Section {
  _Section({
    required this.code,
    required this.moduleCode,
    required this.moduleAr,
    required this.moduleEn,
    required this.labelAr,
    required this.labelEn,
    required this.level,
    required this.actions,
    required this.denied,
    required this.details,
    required this.moduleOrder,
    required this.navOrder,
  });

  final String code;
  final String moduleCode;
  final String moduleAr;
  final String moduleEn;
  final String labelAr;
  final String labelEn;
  String level;
  Set<String> actions;
  Set<String> denied;
  final List<_ActionDetail> details;
  final int moduleOrder;
  final int navOrder;

  static _Section fromJson(Object? json) {
    final map = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
    return _Section(
      code: '${map['section_code'] ?? ''}',
      moduleCode: '${map['module_code'] ?? ''}',
      moduleAr: '${map['module_label_ar'] ?? ''}',
      moduleEn: '${map['module_label_en'] ?? ''}',
      labelAr: '${map['label_ar'] ?? ''}',
      labelEn: '${map['label_en'] ?? ''}',
      level: '${map['level'] ?? 'hidden'}',
      actions: {
        for (final code in (map['actions'] as List?) ?? const []) '$code',
      },
      denied: {
        for (final code in (map['denied_actions'] as List?) ?? const []) '$code',
      },
      details: [
        for (final row in (map['action_details'] as List?) ?? const [])
          if (row is Map)
            _ActionDetail(
              code: '${row['code'] ?? ''}',
              labelAr: '${row['label_ar'] ?? ''}',
              labelEn: '${row['label_en'] ?? ''}',
              descriptionAr: '${row['description_ar'] ?? ''}',
              descriptionEn: '${row['description_en'] ?? ''}',
            ),
      ],
      moduleOrder: map['module_order'] is int ? map['module_order'] as int : 0,
      navOrder: map['nav_order'] is int ? map['nav_order'] as int : 0,
    );
  }
}

class _ClientRow {
  const _ClientRow({required this.id, required this.name});

  final int id;
  final String name;

  static _ClientRow fromJson(Object? json) {
    final map = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
    return _ClientRow(
      id: map['client_id'] is int ? map['client_id'] as int : 0,
      name: '${map['name'] ?? ''}',
    );
  }
}

class _AccessPermissionsPageState extends State<AccessPermissionsPage> {
  final _guideSearch = TextEditingController();
  bool _clientsTab = false;
  bool _loading = true;
  String? _note;
  List<EmployeeRow>? _people;
  List<DepartmentRow> _departments = const [];
  List<_ClientRow> _clients = const [];
  final Set<int> _expanded = {};

  int? _selectedUserId;
  String _selectedName = '';
  List<_Section>? _sections;
  List<({int departmentId, Set<String> codes})> _grants = const [];
  Map<String, bool> _fields = {};
  Set<String> _financial = {};
  bool _employeeLoading = false;
  bool _saving = false;

  int? _selectedClientId;
  bool _clientLoading = false;
  List<({int id, String name, String status})> _clientProjects = const [];

  @override
  void initState() {
    super.initState();
    _guideSearch.addListener(() {
      if (mounted) setState(() {});
    });
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant AccessPermissionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) unawaited(_load());
  }

  @override
  void dispose() {
    _guideSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      widget.api.get('/internal/people', query: const {'page_size': '500'}),
      widget.api.get('/departments'),
      widget.api.get('/internal/clients'),
    ]);
    if (!mounted) return;
    final people = results[0];
    final departments = results[1];
    final clients = results[2];
    setState(() {
      final items = people.map?['items'];
      _people = items is List
          ? [for (final row in items) EmployeeRow.fromJson(row)]
          : null;
      _departments = departments.list == null
          ? const []
          : [for (final row in departments.list!) DepartmentRow.fromJson(row)];
      final clientItems = clients.map?['items'];
      _clients = clientItems is List
          ? [for (final row in clientItems) _ClientRow.fromJson(row)]
          : const [];
      _loading = false;
      if (!people.ok) {
        _note = cpFailure(
          people,
          'دليل الموظفين',
          rtl: Directionality.of(context) == TextDirection.rtl,
        );
      }
    });
  }

  Future<void> _selectEmployee(EmployeeRow employee) async {
    setState(() {
      _selectedUserId = employee.userId;
      _selectedName = employee.name;
      _employeeLoading = true;
      _sections = null;
      _note = null;
    });
    final id = employee.userId;
    final results = await Future.wait([
      widget.api.get('/internal/users/$id/section-access'),
      widget.api.get('/internal/users/$id/department-permissions'),
      widget.api.get('/internal/users/$id/card-fields'),
      widget.api.get('/internal/users/$id/financial-permissions'),
    ]);
    if (!mounted || _selectedUserId != id) return;
    final access = results[0];
    final departmentPermissions = results[1];
    final cardFields = results[2];
    final financial = results[3];
    setState(() {
      _employeeLoading = false;
      final resolved = access.map?['resolved'];
      _sections = resolved is List
          ? [for (final row in resolved) _Section.fromJson(row)]
          : null;
      final grants = departmentPermissions.map?['grants'];
      _grants = grants is List
          ? [
              for (final row in grants)
                if (row is Map && row['department_id'] is int)
                  (
                    departmentId: row['department_id'] as int,
                    codes: {
                      for (final code in (row['permission_codes'] as List?) ?? const [])
                        '$code',
                    },
                  ),
            ]
          : const [];
      final fields = cardFields.map?['fields'];
      _fields = fields is List
          ? {
              for (final row in fields)
                if (row is Map && row['field_code'] != null)
                  '${row['field_code']}': row['is_visible'] == true,
            }
          : {};
      final codes = financial.map?['permission_codes'];
      _financial = {
        for (final code in codes is List ? codes : const []) '$code',
      };
      if (!access.ok) {
        _note = cpFailure(
          access,
          'أذونات الموظف',
          rtl: Directionality.of(context) == TextDirection.rtl,
        );
      }
    });
  }

  Future<void> _selectClient(_ClientRow client) async {
    setState(() {
      _selectedClientId = client.id;
      _clientLoading = true;
      _clientProjects = const [];
      _note = null;
    });
    final result = await widget.api.get(
      '/internal/projects',
      query: {'client_id': '${client.id}'},
    );
    if (!mounted || _selectedClientId != client.id) return;
    setState(() {
      _clientLoading = false;
      final rows = result.list ?? (result.map?['items'] as List?);
      _clientProjects = rows is List
          ? [
              for (final row in rows)
                if (row is Map && row['project_id'] is int)
                  (
                    id: row['project_id'] as int,
                    name: '${row['name'] ?? ''}',
                    status: '${row['status'] ?? ''}',
                  ),
            ]
          : const [];
    });
  }

  Future<void> _save(String Function(String, String) t) async {
    final id = _selectedUserId;
    final sections = _sections;
    if (id == null || sections == null || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final results = await Future.wait([
      widget.api.put(
        '/internal/users/$id/section-access',
        body: {
          'sections': [
            for (final section in sections)
              {
                'section_code': section.code,
                'level': section.level,
                'actions': section.actions.toList()..sort(),
              },
          ],
        },
      ),
      widget.api.put(
        '/internal/users/$id/department-permissions',
        body: {
          'grants': [
            for (final grant in _grants)
              {
                'department_id': grant.departmentId,
                'permission_codes': grant.codes.toList()..sort(),
              },
          ],
        },
      ),
      widget.api.put(
        '/internal/users/$id/card-fields',
        body: {
          'fields': [
            for (final entry in _fields.entries)
              {'field_code': entry.key, 'is_visible': entry.value},
          ],
        },
      ),
      widget.api.put(
        '/internal/users/$id/financial-permissions',
        body: {'permission_codes': _financial.toList()..sort()},
      ),
    ]);
    if (!mounted) return;
    final refused = results.where((result) => !result.ok).toList();
    setState(() {
      _saving = false;
      _note = refused.isEmpty
          ? t('تم حفظ أذونات الموظف.', 'The employee’s permissions were saved.')
          : cpFailure(
              refused.first,
              t('الأذونات', 'the permissions'),
              rtl: Directionality.of(context) == TextDirection.rtl,
            );
    });
  }

  List<EmployeeRow> _peopleIn(int departmentId) => [
    for (final person in _people ?? const <EmployeeRow>[])
      if (person.departmentId == departmentId) person,
  ];

  List<EmployeeRow> get _unassigned => [
    for (final person in _people ?? const <EmployeeRow>[])
      if (person.departmentId == null) person,
  ];

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final people = _people;

    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
        eyebrow: t('لوحة التحكم', 'Control Panel'),
        title: t('أذونات الوصول', 'Access Permissions'),
        description: t(
          'المكان الوحيد لتحديد ما يراه ويفعله كل موظف وكل عميل.',
          'The one place that decides what every employee and every client sees and does.',
        ),
        refreshLabel: _loading ? t('جارٍ التحديث...', 'Refreshing...') : t('تحديث', 'Refresh'),
        onRefresh: _loading ? null : () => unawaited(_load()),
        children: [
          if (_note != null) ...[
            HrNote(_note!, color: DesktopTokens.accent),
            const SizedBox(height: DesktopTokens.space16),
          ],
          Row(
            children: [
              Expanded(
                child: _TabCard(
                  selected: !_clientsTab,
                  title: t('صلاحيات الموظف', 'Employee permissions'),
                  description: t(
                    'الصفحات ونطاق البيانات والإجراءات وبنود بطاقة الموظف لكل موظف.',
                    'Pages, data scope, actions and employee-card fields for each employee.',
                  ),
                  count: people?.length,
                  onPressed: () => setState(() => _clientsTab = false),
                ),
              ),
              const SizedBox(width: DesktopTokens.space20),
              Expanded(
                child: _TabCard(
                  selected: _clientsTab,
                  title: t('أذونات العميل', 'Client permissions'),
                  description: t(
                    'ما يراه كل عميل ويعتمده في بوابة العملاء، لكل مشروع.',
                    'What each client sees and approves in the client portal, per project.',
                  ),
                  count: _clients.isEmpty ? null : _clients.length,
                  onPressed: () => setState(() => _clientsTab = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          if (_clientsTab) _clientTab(t) else _employeeTab(t),
        ],
      ),
    );
  }

  Widget _employeeTab(String Function(String, String) t) {
    final query = _guideSearch.text.trim().toLowerCase();
    final departments = [
      for (final department in _departments)
        (
          id: department.id,
          name: department.name,
          members: [
            for (final person in _peopleIn(department.id))
              if (query.isEmpty || person.name.toLowerCase().contains(query)) person,
          ],
        ),
    ];
    final unassigned = [
      for (final person in _unassigned)
        if (query.isEmpty || person.name.toLowerCase().contains(query)) person,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 340,
          child: FinancePanel(
            eyebrow: t('الدليل', 'Directory'),
            title: t('الأقسام', 'Departments'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CpField(
                  label: t('بحث سريع عن موظف...', 'Quick employee search...'),
                  controller: _guideSearch,
                ),
                const SizedBox(height: DesktopTokens.space12),
                for (final department in departments)
                  _GuideGroup(
                    name: department.name,
                    members: department.members,
                    open: _expanded.contains(department.id),
                    onToggle: () => setState(() {
                      if (!_expanded.remove(department.id)) {
                        _expanded.add(department.id);
                      }
                    }),
                    selectedId: _selectedUserId,
                    onPick: _selectEmployee,
                  ),
                _GuideGroup(
                  name: t('بدون قسم', 'No department'),
                  members: unassigned,
                  open: _expanded.contains(-1),
                  onToggle: () => setState(() {
                    if (!_expanded.remove(-1)) _expanded.add(-1);
                  }),
                  selectedId: _selectedUserId,
                  onPick: _selectEmployee,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: DesktopTokens.space20),
        Expanded(
          child: _selectedUserId == null
              ? FinancePanel(
                  eyebrow: t('لا يوجد تحديد', 'Nothing selected'),
                  title: t('اختار موظف', 'Pick an employee'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      t(
                        'افتح قسمًا من القائمة واختر موظفًا، أو استخدم البحث السريع.',
                        'Open a department in the list and pick an employee, or use the quick search.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: DesktopTokens.meta,
                        fontSize: 15,
                        height: 1.7,
                      ),
                    ),
                  ),
                )
              : _employeeEditor(t),
        ),
      ],
    );
  }

  Widget _employeeEditor(String Function(String, String) t) {
    final sections = _sections;
    if (_employeeLoading || sections == null) {
      return FinancePanel(
        eyebrow: t('الموظف', 'Employee'),
        title: _selectedName,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
        ),
      );
    }
    final modules = <String, List<_Section>>{};
    for (final section in sections) {
      modules.putIfAbsent(section.moduleCode, () => []).add(section);
    }
    final moduleKeys = modules.keys.toList()
      ..sort((a, b) => (modules[a]!.first.moduleOrder)
          .compareTo(modules[b]!.first.moduleOrder));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinancePanel(
          eyebrow: t('الموظف', 'Employee'),
          title: _selectedName,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final key in moduleKeys) _summaryLine(modules[key]!, t),
              const SizedBox(height: DesktopTokens.space12),
              _deniedLine(sections, t),
              const SizedBox(height: DesktopTokens.space12),
              Text(
                t(
                  'كارت الموظف: ${_visibleFieldsLine(t)}',
                  'Employee card: ${_visibleFieldsLine(t)}',
                ),
                style: const TextStyle(
                  color: DesktopTokens.secondary,
                  fontSize: 13.5,
                  height: 1.6,
                ),
              ),
              for (final grant in _grants)
                Text(
                  '${t('القسم', 'Department')} ${_departmentName(grant.departmentId, t)}: '
                  '${_codesLine(grant.codes, t)}',
                  style: const TextStyle(
                    color: DesktopTokens.secondary,
                    fontSize: 13.5,
                    height: 1.6,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: DesktopTokens.space20),
        FinancePanel(
          eyebrow: t('ما يظهر له', 'What they see'),
          title: t('الصفحات ونطاق البيانات', 'Pages and data scope'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(
                  'علِّم على القسم لإظهاره كله، أو افتحه واختر الصفحات واحدة واحدة. «ملفه فقط» يعرض بيانات الموظف نفسه فقط، و«قسمه فقط» يضيف زملاءه في نفس القسم.',
                  'Tick a module to show all of it, or open it and choose the pages one by one. “Their file only” shows the employee’s own data, and “their department only” adds their colleagues in the same department.',
                ),
                style: const TextStyle(
                  color: DesktopTokens.meta,
                  fontSize: 13,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: DesktopTokens.space16),
              for (final key in moduleKeys)
                _ModuleBlock(
                  module: modules[key]!,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                  onLevel: (section, level) => setState(() => section.level = level),
                  onAction: (section, code, on) => setState(() {
                    if (on) {
                      section.actions.add(code);
                    } else {
                      section.actions.remove(code);
                    }
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: DesktopTokens.space20),
        FinancePanel(
          eyebrow: t('كارت الموظف', 'Employee card'),
          title: t('ما يراه الموظف في كارته الخاص', 'What the employee sees on their own card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in _fields.entries)
                CheckboxListTile(
                  value: entry.value,
                  onChanged: (checked) =>
                      setState(() => _fields[entry.key] = checked == true),
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    t(
                      _cardFieldLabels[entry.key]?.$1 ?? entry.key,
                      _cardFieldLabels[entry.key]?.$2 ?? entry.key,
                    ),
                    style: const TextStyle(color: DesktopTokens.ink, fontSize: 14),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: DesktopTokens.space20),
        FinancePanel(
          eyebrow: t('الصلاحيات المالية', 'Financial permissions'),
          title: t('صلاحيات الإجراءات على الأقسام', 'Department action permissions'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final department in _departments)
                Padding(
                  padding: const EdgeInsets.only(bottom: DesktopTokens.space8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 220,
                        child: Text(
                          department.name,
                          style: const TextStyle(
                            color: DesktopTokens.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      for (final action in _deptActions.entries)
                        Expanded(
                          child: CheckboxListTile(
                            value: _grantFor(department.id).contains(action.key),
                            onChanged: (checked) => setState(() {
                              final codes = _grantFor(department.id);
                              if (checked == true) {
                                codes.add(action.key);
                              } else {
                                codes.remove(action.key);
                              }
                              _setGrant(department.id, codes);
                            }),
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              action.value.$1,
                              style: const TextStyle(
                                color: DesktopTokens.secondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: DesktopTokens.space16),
              HrSectionHeading(t('الصلاحيات المالية', 'Financial permissions')),
              const SizedBox(height: DesktopTokens.space8),
              for (final code in _financialCodes)
                CheckboxListTile(
                  value: _financial.contains(code),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _financial.add(code);
                    } else {
                      _financial.remove(code);
                    }
                  }),
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    code,
                    style: const TextStyle(color: DesktopTokens.ink, fontSize: 13.5),
                  ),
                ),
              const SizedBox(height: DesktopTokens.space16),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FinanceButton(
                  label: _saving ? t('جارٍ الحفظ...', 'Saving...') : t('حفظ', 'Save'),
                  onPressed: _saving ? null : () => unawaited(_save(t)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Set<String> _grantFor(int departmentId) {
    for (final grant in _grants) {
      if (grant.departmentId == departmentId) return {...grant.codes};
    }
    return <String>{};
  }

  void _setGrant(int departmentId, Set<String> codes) {
    _grants = [
      for (final grant in _grants)
        if (grant.departmentId != departmentId) grant,
      (departmentId: departmentId, codes: codes),
    ];
  }

  String _departmentName(int id, String Function(String, String) t) {
    for (final department in _departments) {
      if (department.id == id) return department.name;
    }
    return t('بدون قسم', 'No department');
  }

  String _codesLine(Set<String> codes, String Function(String, String) t) {
    if (codes.isEmpty) return t('مفيش', 'none');
    // The summary line speaks Arabic where the matrix's column headings are
    // the web's English words: "القسم DESIGN TEAM: عرض، إضافة، تعديل".
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return [
      for (final action in _deptActions.entries)
        if (codes.contains(action.key))
          rtl ? (_deptActionAr[action.key] ?? action.key) : action.value.$2,
    ].join('، ');
  }

  String _visibleFieldsLine(String Function(String, String) t) {
    final visible = [
      for (final entry in _fields.entries)
        if (entry.value) entry.key,
    ];
    if (visible.length == _fields.length && _fields.isNotEmpty) {
      return t('كل البنود', 'all items');
    }
    if (visible.isEmpty) return t('مفيش', 'none');
    return [
      for (final code in visible)
        t(_cardFieldLabels[code]?.$1 ?? code, _cardFieldLabels[code]?.$2 ?? code),
    ].join('، ');
  }

  Widget _summaryLine(List<_Section> sections, String Function(String, String) t) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final visible = [
      for (final section in sections)
        if (section.level != 'hidden') t(section.labelAr, section.labelEn),
    ];
    final hidden = sections.where((section) => section.level == 'hidden').length;
    final name = t(sections.first.moduleAr, sections.first.moduleEn);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        hidden == 0 && visible.isNotEmpty
            ? '$name: ${visible.join('، ')} — ${t('وصول كامل', 'full access')}'
            : visible.isEmpty
            ? '$name: ${t('مخفي', 'hidden')}'
            : '$name: ${visible.join('، ')} — $hidden ${t('مخفي', 'hidden')}',
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        style: const TextStyle(
          color: DesktopTokens.secondary,
          fontSize: 13.5,
          height: 1.7,
        ),
      ),
    );
  }

  Widget _deniedLine(List<_Section> sections, String Function(String, String) t) {
    final groups = <String, List<String>>{};
    for (final section in sections) {
      if (section.denied.isEmpty) continue;
      final labels = [
        for (final detail in section.details)
          if (section.denied.contains(detail.code))
            t(detail.labelAr, detail.labelEn),
      ];
      if (labels.isEmpty) continue;
      groups.putIfAbsent(t(section.labelAr, section.labelEn), () => []).addAll(labels);
    }
    if (groups.isEmpty) return const SizedBox.shrink();
    final text = groups.entries
        .map((entry) => '${entry.key} (${entry.value.join('، ')})')
        .join('؛ ');
    return Text(
      '${t('إجراءات ممنوعة', 'Forbidden actions')}: $text',
      style: const TextStyle(
        color: DesktopTokens.secondary,
        fontSize: 13.5,
        height: 1.7,
      ),
    );
  }

  Widget _clientTab(String Function(String, String) t) {
    final query = _guideSearch.text.trim().toLowerCase();
    final clients = [
      for (final client in _clients)
        if (query.isEmpty || client.name.toLowerCase().contains(query)) client,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 340,
          child: FinancePanel(
            eyebrow: t('الدليل', 'Directory'),
            title: t('العملاء', 'Clients'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CpField(
                  label: t('بحث سريع عن عميل...', 'Quick client search...'),
                  controller: _guideSearch,
                ),
                const SizedBox(height: DesktopTokens.space12),
                for (final client in clients)
                  InkWell(
                    onTap: () => unawaited(_selectClient(client)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DesktopTokens.space8,
                        vertical: DesktopTokens.space8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
                        color: _selectedClientId == client.id
                            ? DesktopTokens.accentSoft
                            : Colors.transparent,
                      ),
                      child: Text(
                        client.name,
                        style: const TextStyle(
                          color: DesktopTokens.ink,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: DesktopTokens.space20),
        Expanded(
          child: _selectedClientId == null
              ? FinancePanel(
                  eyebrow: t('لا يوجد تحديد', 'Nothing selected'),
                  title: t('اختر عميلًا أعلاه', 'Pick a client above'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      t(
                        'ستظهر هنا إعدادات بوابة العميل لمشاريعهم.',
                        'Their client-portal settings, per project, appear here.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: DesktopTokens.meta,
                        fontSize: 15,
                        height: 1.7,
                      ),
                    ),
                  ),
                )
              : FinancePanel(
                  eyebrow: t('بوابة العميل', 'Client portal'),
                  title: _clients
                      .where((client) => client.id == _selectedClientId)
                      .map((client) => client.name)
                      .firstOrNull ??
                      '',
                  child: _clientLoading
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: DesktopTokens.accent,
                            ),
                          ),
                        )
                      : _clientProjects.isEmpty
                      ? FinanceEmptyState(
                          eyebrow: t('لا توجد مشاريع', 'No projects'),
                          title: t('لا توجد مشاريع', 'No projects'),
                          description: t(
                            'لا يملك هذا العميل مشاريع بعد',
                            'This client has no projects yet',
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final project in _clientProjects)
                              HrRow(
                                title: project.name,
                                trailing: project.status,
                              ),
                          ],
                        ),
                ),
        ),
      ],
    );
  }
}

/// One of the two switch cards at the top of the page.
class _TabCard extends StatelessWidget {
  const _TabCard({
    required this.selected,
    required this.title,
    required this.description,
    required this.count,
    required this.onPressed,
  });

  final bool selected;
  final String title;
  final String description;
  final int? count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: DesktopTokens.raised,
    shape: RoundedRectangleBorder(
      side: BorderSide(
        color: selected ? DesktopTokens.accent : DesktopTokens.hairline,
      ),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(DesktopTokens.space20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: DesktopTokens.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: DesktopTokens.space8),
                  Text(
                    description,
                    style: const TextStyle(
                      color: DesktopTokens.meta,
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: DesktopTokens.space12),
            Text(
              count == null ? '' : '$count',
              style: TextStyle(
                color: selected ? DesktopTokens.accent : DesktopTokens.secondary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One department in the directory: its name and headcount, and the people
/// inside it once it is opened.
class _GuideGroup extends StatelessWidget {
  const _GuideGroup({
    required this.name,
    required this.members,
    required this.open,
    required this.onToggle,
    required this.selectedId,
    required this.onPick,
  });

  final String name;
  final List<EmployeeRow> members;
  final bool open;
  final VoidCallback onToggle;
  final int? selectedId;
  final void Function(EmployeeRow employee) onPick;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DesktopTokens.space8),
          child: Row(
            children: [
              Icon(
                open ? Icons.expand_more : Icons.chevron_left,
                size: 18,
                color: DesktopTokens.meta,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: DesktopTokens.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${members.length}',
                style: const TextStyle(
                  color: DesktopTokens.accent,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
      if (open)
        for (final member in members)
          InkWell(
            onTap: () => onPick(member),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DesktopTokens.space8,
                vertical: DesktopTokens.space8,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
                color: selectedId == member.userId
                    ? DesktopTokens.accentSoft
                    : Colors.transparent,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      member.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: DesktopTokens.ink,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if ((member.jobTitle ?? '').isNotEmpty)
                    Flexible(
                      child: Text(
                        member.jobTitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: DesktopTokens.meta,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
    ],
  );
}

/// One module of the permission editor: its name, how many of its pages are
/// visible, and the pages themselves.
class _ModuleBlock extends StatelessWidget {
  const _ModuleBlock({
    required this.module,
    required this.rtl,
    required this.onLevel,
    required this.onAction,
  });

  final List<_Section> module;
  final bool rtl;
  final void Function(_Section section, String level) onLevel;
  final void Function(_Section section, String code, bool on) onAction;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => rtl ? ar : en;
    final visible = module.where((section) => section.level != 'hidden').length;
    return Container(
      margin: const EdgeInsets.only(bottom: DesktopTokens.space12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        border: Border.all(color: DesktopTokens.hairline),
      ),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: DesktopTokens.space12),
        title: Row(
          children: [
            Expanded(
              child: Text(
                t(module.first.moduleAr, module.first.moduleEn),
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            // A number over a number is not Arabic text: it is kept
            // left-to-right so the count cannot read as its own inverse.
            Text(
              '$visible / ${module.length}',
              textDirection: TextDirection.ltr,
              style: const TextStyle(color: DesktopTokens.accent, fontSize: 12.5),
            ),
          ],
        ),
        childrenPadding: const EdgeInsets.symmetric(
          horizontal: DesktopTokens.space12,
          vertical: DesktopTokens.space8,
        ),
        children: [
          for (final section in module) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    t(section.labelAr, section.labelEn),
                    style: const TextStyle(
                      color: DesktopTokens.secondary,
                      fontSize: 13,
                    ),
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    initialValue: section.level,
                    isExpanded: true,
                    dropdownColor: DesktopTokens.overlay,
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final level in _levels.entries)
                        DropdownMenuItem(
                          value: level.key,
                          child: Text(
                            t(level.value.$1, level.value.$2),
                            style: const TextStyle(
                              color: DesktopTokens.ink,
                              fontSize: 13,
                            ),
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) onLevel(section, value);
                    },
                  ),
                ),
              ],
            ),
            if (section.details.isNotEmpty && section.level != 'hidden')
              Padding(
                padding: const EdgeInsets.only(top: DesktopTokens.space4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final detail in section.details)
                      CheckboxListTile(
                        value: section.actions.contains(detail.code),
                        onChanged: (checked) =>
                            onAction(section, detail.code, checked == true),
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          t(detail.labelAr, detail.labelEn),
                          style: const TextStyle(
                            color: DesktopTokens.ink,
                            fontSize: 12.5,
                          ),
                        ),
                        subtitle: Text(
                          t(detail.descriptionAr, detail.descriptionEn),
                          style: const TextStyle(
                            color: DesktopTokens.meta,
                            fontSize: 11.5,
                            height: 1.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const Divider(height: 16, color: DesktopTokens.hairline),
          ],
        ],
      ),
    );
  }
}
