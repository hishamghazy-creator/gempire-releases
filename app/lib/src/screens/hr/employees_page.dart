// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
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
  List<EmployeeRow>? _employees;
  List<DepartmentRow>? _departments;
  Map<int, String> _roles = const {};
  /// A department id of -1 means "no department": the chip the web draws as
  /// Unassigned. Null still means every department.
  static const _unassigned = -1;
  int? _departmentFilter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      widget.api.get('/internal/employees'),
      widget.api.get('/departments'),
      widget.api.get('/organizational-roles'),
    ]);
    if (!mounted) return;
    final employees = results[0];
    final departments = results[1];
    final roles = results[2];
    setState(() {
      final items = employees.map?['items'];
      _employees = items is List
          ? [for (final row in items) EmployeeRow.fromJson(row)]
          : null;
      _departments = departments.ok && departments.list != null
          ? [for (final row in departments.list!) DepartmentRow.fromJson(row)]
          : null;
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
      color: DesktopTokens.canvas,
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
        else ...[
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
