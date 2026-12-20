/// ظهور مساحة العمل, the web's `/control-panel/workspace-visibility` page.
///
/// Which modules the workspace shows by default - per role and per department.
/// What one employee sees is set in Access Permissions alone, and none of this
/// decides what anyone may do: every endpoint checks authorization itself.
///
/// The read is the server's own (`/internal/workspace/visibility`). The two save
/// buttons are drawn where the web draws them, and each says in one line that
/// the desktop cannot send that change yet: the page that saves was never
/// observed, and a button that pretends to save is worse than one that says it
/// cannot.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../shell/desktop_shell.dart';
import 'control_panel_kit.dart';

class ControlPanelWorkspaceVisibilityPage extends StatefulWidget {
  const ControlPanelWorkspaceVisibilityPage({super.key, required this.api});

  final PageApi api;

  @override
  State<ControlPanelWorkspaceVisibilityPage> createState() =>
      _ControlPanelWorkspaceVisibilityPageState();
}

class _ControlPanelWorkspaceVisibilityPageState
    extends State<ControlPanelWorkspaceVisibilityPage> {
  /// The eight modules the workspace carries, in the web's own order and with
  /// the web's own labels: the module list is seeded by the server, and this is
  /// the same set the modules page prints.
  static const _modules = [
    (code: 'access', label: 'Access'),
    (code: 'clients', label: 'Clients'),
    (code: 'communication', label: 'Communication'),
    (code: 'control_panel', label: 'Control Panel'),
    (code: 'finance', label: 'Finance'),
    (code: 'people', label: 'People'),
    (code: 'performance', label: 'Performance'),
    (code: 'work', label: 'Work'),
  ];

  /// The six levels of the approved hierarchy, in the web's order.
  static const _roles = [
    (key: 'owner', label: 'Owner'),
    (key: 'operations_manager', label: 'Operations Manager'),
    (key: 'operations_coordinator', label: 'Operations Coordinator'),
    (key: 'account_manager', label: 'Account Manager'),
    (key: 'team_leader', label: 'Team Leader'),
    (key: 'team_member', label: 'Team Member'),
  ];

  String _module = 'work';
  Map<String, dynamic> _body = const {};
  Map<String, bool> _rolesOn = const {};
  List<({String name, bool? visible})> _departments = const [];
  String _moduleNote = '';
  bool _loading = true;
  String? _note;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get(
      '/internal/workspace/visibility',
      query: {'module': _module},
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _body = cpMap(result.json) ?? const {};
        _rolesOn = _readRoles(_body);
        _departments = _readDepartments(_body);
        _moduleNote = cpStr(
          cpField(_body, const ['module_description', 'description', 'note']),
        );
        _note = null;
      } else {
        _note = switch (result.kind) {
          ApiResultKind.offline => _t(
            'مفيش اتصال. الصفحة دي بتقرا من السيرفر.',
            'No connection. This page reads from the server.',
          ),
          _ => _t('مقدرناش نقرا ظهور مساحة العمل.', "Couldn't load the workspace visibility"),
        };
      }
    });
  }

  /// The role defaults under whichever name the answer carries them: a map of
  /// role key to flag, or a list of rows with a role and an `is_visible`.
  Map<String, bool> _readRoles(Map<String, dynamic> body) {
    final roles = cpField(body, const ['role_defaults', 'roleDefaults', 'roles']);
    final found = <String, bool>{};
    if (roles is Map) {
      for (final entry in roles.entries) {
        found['${entry.key}'] = cpBool(entry.value);
      }
    } else {
      for (final row in cpRows(roles)) {
        final key = cpStr(
          cpField(row, const ['role', 'role_key', 'roleKey', 'tier', 'code']),
        ).toLowerCase();
        if (key.isEmpty) continue;
        found[key] = cpBool(cpField(row, const ['is_visible', 'isVisible', 'visible']));
      }
    }
    return found;
  }

  List<({String name, bool? visible})> _readDepartments(Map<String, dynamic> body) {
    final rows = cpRows(cpField(body, const ['departments', 'department_defaults', 'departmentDefaults']));
    return [
      for (final row in rows)
        (
          name: cpStr(cpField(row, const ['name', 'department', 'department_name']), '—'),
          visible: cpField(row, const ['is_visible', 'isVisible', 'visible']) == null
              ? null
              : cpBool(cpField(row, const ['is_visible', 'isVisible', 'visible'])),
        ),
    ];
  }

  String get _unsaved =>
      _t('الحفظ من الجهاز لسه مش موصّل — الصفحة دي بتقرا الحالة الحالية.', 'Saving from this PC is not wired yet — this page reads the current state.');

  @override
  Widget build(BuildContext context) {
    return CpPage(
      eyebrow: _t('لوحة التحكم', 'Control Panel'),
      title: _t('ظهور مساحة العمل', 'Workspace visibility'),
      subtitle: _t(
        'الموديولات اللي بتظهر في القائمة افتراضيًا — حسب الدور وحسب القسم. اللي موظف واحد بيشوفه بيتحدد في صلاحيات '
            'الوصول بس. ده مش بيحدد حد مسموح له يعمل إيه: كل endpoint بيتحقق من الصلاحية لوحده.',
        'Which navigation modules employees see by default, by role and department, plus employee-level exceptions. '
            'This never decides what anyone is allowed to do: every endpoint enforces authorization separately.',
      ),
      children: [
        if (_note != null) CpNote(_note!),
        Row(
          children: [
            CpButton(
              _t('فتح صلاحيات الوصول', 'Open Access Permissions'),
              compact: true,
              onPressed: () =>
                  ShellNavigator.maybeOf(context)?.open('/control-panel/access-permissions'),
            ),
          ],
        ),
        _moduleCard(),
        _rolesCard(),
        _departmentsCard(),
      ],
    );
  }

  Widget _moduleCard() => CpCard(
    eyebrow: _t('الوحدة', 'Module'),
    title: _t('اختر وحدة من مساحة العمل', 'Pick a module of the workspace'),
    children: [
      CpFormRow(
        children: [
          CpField(
            label: _t('الوحدة', 'Module'),
            flex: 2,
            child: CpSelect(
              value: _module,
              items: [for (final module in _modules) (value: module.code, label: module.label)],
              onChanged: (next) {
                if (next == null || next == _module) return;
                setState(() => _module = next);
                _load();
              },
            ),
          ),
          const Spacer(flex: 3),
        ],
      ),
      if (_moduleNote.isNotEmpty)
        Text(
          _moduleNote,
          style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5, height: 1.6),
        ),
    ],
  );

  Widget _rolesCard() => CpCard(
    eyebrow: _t('الإعدادات الافتراضية للدور', 'Role defaults'),
    title: _t('حسب المستوى المعتمد', 'By the approved tier'),
    note: _t(
      'المالك ← مدير العمليات ← منسق العمليات ← مدير الحساب ← قائد الفريق ← عضو الفريق.',
      'Owner ← Operations Manager ← Operations Coordinator ← Account Manager ← Team Leader ← Team Member.',
    ),
    children: [
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
        )
      else
        Wrap(
          spacing: 22,
          runSpacing: 4,
          children: [
            for (final role in _roles)
              CpCheck(
                label: role.label,
                value: _rolesOn[role.key] ?? false,
                onChanged: (next) => setState(() {
                  _rolesOn = {..._rolesOn, role.key: next};
                }),
              ),
          ],
        ),
      Row(
        children: [
          CpButton(_t('حفظ الإعدادات الافتراضية للدور', 'Save role defaults'), onPressed: null),
        ],
      ),
      Text(
        _unsaved,
        style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, height: 1.5),
      ),
    ],
  );

  Widget _departmentsCard() => CpCard(
    eyebrow: _t('الإعدادات الافتراضية للقسم', 'Department defaults'),
    title: _t('حسب القسم', 'By department'),
    note: _t(
      'يتجاوز هذا الإعداد الافتراضي للدور لكل موظف موجود حاليًا في ذلك القسم. إذا كان الموظف ينتمي إلى عدة أقسام، '
          'فإن أي قسم يمنح الرؤية يكون هو الغالب.',
      'This overrides the role default for every employee currently in that department. If an employee belongs to '
          'several departments, any department that grants visibility wins.',
    ),
    children: [
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
        )
      else if (_departments.isEmpty)
        CpEmptyState(
          eyebrow: _t('مفيش أقسام', 'No departments'),
          title: _t('مفيش أقسام ترجع من السيرفر', 'No departments came back'),
        )
      else
        CpTable(
          columns: [
            CpColumn(_t('القسم', 'Department'), flex: 4),
            CpColumn(_t('مرئي', 'Visible'), flex: 3),
          ],
          rows: [
            for (final department in _departments)
              [
                CpCell(department.name, strong: true),
                SizedBox(
                  width: 320,
                  child: CpSelect(
                    value: department.visible == null ? '' : '${department.visible}',
                    items: [
                      (
                        value: '',
                        label: _t('غير مُهيَّأ (استخدام الإعداد الافتراضي للدور)', 'Not set (use the role default)'),
                      ),
                      (value: 'true', label: _t('مرئي', 'Visible')),
                      (value: 'false', label: _t('مخفي', 'Hidden')),
                    ],
                    onChanged: (next) => setState(() {
                      _departments = [
                        for (final row in _departments)
                          row.name == department.name
                              ? (name: row.name, visible: next == null || next.isEmpty ? null : next == 'true')
                              : row,
                      ];
                    }),
                  ),
                ),
              ],
          ],
        ),
      Row(
        children: [
          CpButton(_t('حفظ الإعدادات الافتراضية للقسم', 'Save department defaults'), onPressed: null),
        ],
      ),
      Text(
        _unsaved,
        style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, height: 1.5),
      ),
    ],
  );
}
