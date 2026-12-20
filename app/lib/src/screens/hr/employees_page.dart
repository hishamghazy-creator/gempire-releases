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

/// The people directory, built the way the web builds it: a search field, one
/// chip per department with its headcount, then the rows.
///
/// The rows are read from the same three endpoints the web reads -
/// `/internal/employees`, `/departments` and `/organizational-roles` - so a
/// person's department and role are named here exactly as the web names them,
/// including the misspellings the company typed into its own departments.
class EmployeesPage extends StatefulWidget {
  const EmployeesPage({super.key, required this.api});

  final PageApi api;

  @override
  State<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends State<EmployeesPage> {
  final _search = TextEditingController();

  /// True when the last read never left this PC. The directory is one of the
  /// types the engine carries, so the screen says "nothing saved here yet"
  /// rather than "no matching people".
  bool _offline = false;

  // The «موظف جديد» panel. The web keeps it on the page, above the directory,
  // with one button that opens the form; the form writes to the same endpoint
  // the web posts to.
  bool _showNew = false;
  bool _saving = false;
  String? _formMessage;
  final _newName = TextEditingController();
  final _newPhone = TextEditingController();
  final _newAddress = TextEditingController();
  final _newHireDate = TextEditingController();
  final _newSalary = TextEditingController();
  String? _newDepartment;
  String? _newRole;
  String? _newTitle;
  bool _newSocialInsurance = false;

  List<EmployeeRow>? _employees;
  List<DepartmentRow>? _departments;
  List<JobTitleRow> _jobTitles = const [];
  Map<int, String> _roles = const {};
  /// A department id of -1 means "no department": the chip the web draws as
  /// Unassigned. Null still means every department.
  static const _unassigned = -1;
  int? _departmentFilter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // The save button is only usable once the person has a name, so the form
    // has to redraw on every keystroke in that field rather than on the next
    // unrelated setState.
    _newName.addListener(_onNameChanged);
    unawaited(_load());
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _search.dispose();
    _newName.removeListener(_onNameChanged);
    _newName.dispose();
    _newPhone.dispose();
    _newAddress.dispose();
    _newHireDate.dispose();
    _newSalary.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      widget.api.get('/internal/employees'),
      widget.api.get('/departments'),
      widget.api.get('/organizational-roles'),
      widget.api.get('/job-titles'),
    ]);
    if (!mounted) return;
    final employees = results[0];
    final departments = results[1];
    final roles = results[2];
    final titles = results[3];
    setState(() {
      // Whether the directory was asked at all. An offline answer carries no
      // rows because the question never left this PC, and that is not the same
      // fact as a directory with nobody in it.
      _offline = employees.kind == ApiResultKind.offline;
      final items = employees.map?['items'];
      _employees = items is List
          ? [for (final row in items) EmployeeRow.fromJson(row)]
          : null;
      _departments = departments.ok && departments.list != null
          ? [for (final row in departments.list!) DepartmentRow.fromJson(row)]
          : null;
      if (titles.kind == ApiResultKind.ok) {
        _jobTitles = JobTitleRow.listFromJson(titles.json);
      }
      final roleRows = roles.list;
      _roles = roleRows == null
          ? const {}
          : {
              for (final row in roleRows)
                if (row is Map)
                  if (row['role_id'] is int)
                    row['role_id'] as int: '${row['role_name'] ?? ''}',
            };
      _loading = false;
    });
  }

  /// The web's own form, field for field: name, department, organisational
  /// role, phone, job title, address, hire date, social insurance, base salary.
  /// The two pickers that are not plain text are the server's lists, not a
  /// copy of them.
  Widget _newEmployeeForm(String Function(String, String) t) {
    final departments = _departments ?? const <DepartmentRow>[];
    final roles = _roles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_formMessage != null) ...[
          Text(
            _formMessage!,
            style: const TextStyle(
              fontSize: 13,
              color: DesktopTokens.accent,
            ),
          ),
          const SizedBox(height: DesktopTokens.space16),
        ],
        FinanceFormGrid(
          fields: [
            FinanceField(label: t('الاسم', 'Name'), controller: _newName),
            HrSelect(
              label: t('القسم', 'Department'),
              keyValue: 'new-employee-department',
              value: _newDepartment,
              hint: t('غير مُسند', 'Unassigned'),
              options: [
                for (final department in departments)
                  (
                    value: '${department.id}',
                    label: department.name,
                  ),
              ],
              onChanged: (value) => setState(() => _newDepartment = value),
            ),
            HrSelect(
              label: t('الدور التنظيمي', 'Organisational role'),
              keyValue: 'new-employee-role',
              value: _newRole,
              hint: t('غير مُسند', 'Unassigned'),
              options: [
                for (final entry in roles.entries)
                  (value: '${entry.key}', label: entry.value),
              ],
              onChanged: (value) => setState(() => _newRole = value),
            ),
            FinanceField(
              label: t('الهاتف', 'Phone'),
              controller: _newPhone,
            ),
            HrSelect(
              label: t('المسمى الوظيفي', 'Job title'),
              keyValue: 'new-employee-title',
              value: _newTitle,
              hint: t('اختر مسمى وظيفيًا', 'Choose a job title'),
              options: [
                for (final title in _jobTitles)
                  (value: title.name, label: title.name),
              ],
              onChanged: (value) => setState(() => _newTitle = value),
            ),
            FinanceField(
              label: t('العنوان', 'Address'),
              controller: _newAddress,
            ),
            FinanceField(
              label: t('تاريخ التعيين', 'Hire date'),
              controller: _newHireDate,
            ),
            HrCheck(
              label: t('تأمين اجتماعي', 'Social insurance'),
              checkLabel: t('مُسجَّل', 'Registered'),
              value: _newSocialInsurance,
              onChanged: (value) =>
                  setState(() => _newSocialInsurance = value),
            ),
            FinanceField(
              label: t('الراتب الأساسي (ج.م)', 'Base salary (EGP)'),
              controller: _newSalary,
              number: true,
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space12),
        HrNote(
          t(
            'المسمى الوظيفي هو العمل الذي يؤديه الشخص. الدور التنظيمي هو مستوى صلاحيته في G-Empire (ما يمكنه اعتماده وإدارته).',
            'The job title is the work the person does. The organisational role is their authority level in G-Empire (what they can approve and manage).',
          ),
        ),
        const SizedBox(height: DesktopTokens.space20),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: HrGoldButton(
            label: _saving ? t('جارٍ الحفظ...', 'Saving...') : t('حفظ', 'Save'),
            onPressed: _newName.text.trim().isEmpty || _saving
                ? null
                : _createEmployee,
          ),
        ),
        const SizedBox(height: DesktopTokens.space12),
        HrNote(
          t(
            'تُمنح بيانات اعتماد تسجيل الدخول وحالة المسؤول الفني بشكل منفصل، من صفحة الملف التعريفي الخاصة بالموظف الجديد.',
            'Login credentials and technical-administrator status are granted separately, from the new employee\'s own profile page.',
          ),
        ),
      ],
    );
  }

  /// Creating the person. The body carries the fields the form filled, and the
  /// two optional numbers are left out when the box is empty rather than sent
  /// as zero: a zero salary is a salary.
  Future<void> _createEmployee() async {
    final name = _newName.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _formMessage = null;
    });
    final salary = double.tryParse(_newSalary.text.trim());
    final result = await widget.api.post(
      '/internal/employees',
      body: {
        'name': name,
        if (_newDepartment != null)
          'department_id': int.tryParse(_newDepartment!),
        if (_newRole != null) 'organizational_role_id': int.tryParse(_newRole!),
        if (_newPhone.text.trim().isNotEmpty) 'phone': _newPhone.text.trim(),
        if (_newTitle != null) 'job_title': _newTitle,
        if (_newAddress.text.trim().isNotEmpty)
          'address': _newAddress.text.trim(),
        if (_newHireDate.text.trim().isNotEmpty)
          'hire_date': _newHireDate.text.trim(),
        'social_insurance': _newSocialInsurance,
        if (salary != null) 'base_salary': salary,
      },
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _formMessage = result.kind == ApiResultKind.ok
          ? t2('تم إنشاء الموظف.', 'Employee created.')
          : t2(
              'تعذّر إنشاء الموظف. راجع البيانات وجرّب تاني.',
              'The employee could not be created. Check the details and try again.',
            );
    });
    if (result.kind == ApiResultKind.ok) {
      _newName.clear();
      _newPhone.clear();
      _newAddress.clear();
      _newHireDate.clear();
      _newSalary.clear();
      setState(() {
        _newDepartment = null;
        _newRole = null;
        _newTitle = null;
        _newSocialInsurance = false;
        _showNew = false;
      });
      await _load();
    }
  }

  String t2(String ar, String en) =>
      Directionality.of(context) == TextDirection.rtl ? ar : en;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final departments = _departments ?? const <DepartmentRow>[];
    final departmentNames = {
      for (final d in departments) d.id: d.name,
    };
    final all = _employees;
    final query = _search.text.trim();
    final rows = (all ?? const <EmployeeRow>[])
        .where(
          (e) =>
              (_departmentFilter == null ||
                  (_departmentFilter == _unassigned
                      ? e.departmentId == null
                      : e.departmentId == _departmentFilter)) &&
              (query.isEmpty || e.name.contains(query)),
        )
        .toList();

    /// The line under a name: job title, then role, unless they are the same
  /// word. The web gives each its own column, so a person with both has two
  /// facts and both are drawn; what is never drawn twice is one fact typed in
  /// two places ("Photographer · photographer").
  String _subtitle(EmployeeRow employee) {
    String normalise(String value) => value.trim().toLowerCase();
    final parts = <String>[];
    final title = employee.jobTitle?.trim() ?? '';
    final role = employee.roleId == null ? '' : (_roles[employee.roleId] ?? '');
    if (title.isNotEmpty) parts.add(title);
    if (role.trim().isNotEmpty &&
        (title.isEmpty || normalise(role) != normalise(title))) {
      parts.add(role.trim());
    }
    return parts.join(' · ');
  }

  int headcount(int? departmentId) =>
        (all ?? const <EmployeeRow>[])
            .where((e) => e.departmentId == departmentId)
            .length;

    // The shell mounts a page body without a Material ancestor of its own,
    // and a field without one asserts. The page owns its surface.
    return Material(
      // The workspace paints the ground (canvas plus the web's two glows);
      // this Material exists to give fields an ancestor, not to fill.
      color: Colors.transparent,
      child: FinancePageBody(
      eyebrow: t('الدليل الداخلي', 'Internal directory'),
      title: t('الموظفون', 'People'),
      description: t(
        'أعضاء الفريق المتاحون في مساحة العمل الحالية.',
        'The team members available in the current workspace.',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: () => unawaited(_load()),
      descriptionLines: 2,
      children: [
        if (_loading && all == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: DesktopTokens.accent),
            ),
          )
        else if (_offline && (all == null || all.isEmpty))
          // No line, and no copy of the directory on this machine. Saying "no
          // matching people" here would report an answer nobody gave, and the
          // chips above would print a zero headcount for every department.
          OfflineEmptyBody(arabic: rtl, kind: OfflineClass.carried)
        else ...[
          HrPanel(
            eyebrow: t('لوحة التحكم', 'Control panel'),
            title: t('موظف جديد', 'New employee'),
            trailing: HrGoldButton(
              label: t('+ إضافة موظف', '+ Add employee'),
              height: 40,
              onPressed: () => setState(() {
                _showNew = !_showNew;
                _formMessage = null;
              }),
            ),
            child: _showNew ? _newEmployeeForm(t) : null,
          ),
          const SizedBox(height: DesktopTokens.space24),
          SizedBox(
            height: 50,
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 14.5),
              decoration: InputDecoration(
                hintText: t('البحث بالاسم...', 'Search by name...'),
                hintStyle: const TextStyle(color: DesktopTokens.meta),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 19,
                  color: DesktopTokens.meta,
                ),
                filled: true,
                fillColor: DesktopTokens.column,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: DesktopTokens.hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: DesktopTokens.hairline),
                ),
              ),
            ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          Wrap(
            spacing: DesktopTokens.space8,
            runSpacing: DesktopTokens.space8,
            children: [
              _DeptChip(
                label: t('كل الأقسام', 'All departments'),
                count: all?.length,
                selected: _departmentFilter == null,
                onTap: () => setState(() => _departmentFilter = null),
              ),
              for (final department in departments)
                _DeptChip(
                  label: department.name,
                  count: headcount(department.id),
                  selected: _departmentFilter == department.id,
                  onTap: () => setState(
                    () => _departmentFilter = department.id,
                  ),
                ),
              // The web carries this chip too, and without it the chips do not
              // add up to the directory's own count: people with no department
              // are a group, not a rounding error.
              _DeptChip(
                label: t('بدون قسم', 'Unassigned'),
                count: headcount(null),
                selected: _departmentFilter == _unassigned,
                onTap: () => setState(() => _departmentFilter = _unassigned),
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space24),
          HrPanel(
            padding: const EdgeInsets.symmetric(
              horizontal: DesktopTokens.space24,
              vertical: DesktopTokens.space12,
            ),
            child: rows.isEmpty
                ? HrEmpty(t('مفيش موظفين مطابقين.', 'No matching people.'))
                : Column(
                    children: [
                      for (final employee in rows)
                        HrRow(
                          title: employee.name,
                          // The web gives the job title and the role a
                          // column each, so when a person has both they are
                          // two facts and both are drawn. The one thing not
                          // drawn twice is the same word twice: "Photographer
                          // · photographer" is the company typing the title in
                          // two places, not two pieces of information.
                          subtitle: _subtitle(employee),
                          trailing: employee.departmentId == null
                              ? t('بدون قسم', 'No department')
                              : (departmentNames[employee.departmentId] ?? ''),
                          pill: HrPill(
                            employee.isActive
                                ? t('نشط', 'active')
                                : t('غير نشط', 'inactive'),
                            color: employee.isActive
                                ? DesktopTokens.success
                                : DesktopTokens.danger,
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

class _DeptChip extends StatelessWidget {
  const _DeptChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DesktopTokens.accentSoft : DesktopTokens.column,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected ? DesktopTokens.accent : DesktopTokens.hairline,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            count == null ? label : '$label · $count',
            style: TextStyle(
              color: selected ? DesktopTokens.accent : DesktopTokens.secondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
