// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import 'hr_data.dart';
import 'hr_widgets.dart';

/// The human-resources hub, tile for tile with the web's page.
///
/// Five tiles: the punch, the departments, the people, the permission view and
/// the accounts view. The two counts on the first three come from the same
/// endpoints the web calls, so the number on the tile and the number on the
/// page behind it cannot disagree.
///
/// A tile whose page this build does not carry is drawn without a press: the
/// shell already hides rail rows it has no screen for, and a tile that opens a
/// stated gap would be the same mistake in a different shape.
class HrOverviewPage extends StatefulWidget {
  const HrOverviewPage({super.key, required this.api, required this.onOpen});

  final PageApi api;
  final ValueChanged<String> onOpen;

  @override
  State<HrOverviewPage> createState() => _HrOverviewPageState();
}

class _HrOverviewPageState extends State<HrOverviewPage> {
  List<DepartmentRow>? _departments;
  int? _people;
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
    ]);
    if (!mounted) return;
    final departments = results[0];
    final people = results[1];
    setState(() {
      _departments = departments.ok && departments.list != null
          ? [for (final row in departments.list!) DepartmentRow.fromJson(row)]
          : null;
      final items = people.map?['items'];
      _people = items is List ? items.length : null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final departmentCount = _departments?.length;
    final activeDepartments =
        _departments?.where((d) => d.isActive).length;

    String count(int? value, String unitAr, String unitEn) => value == null
        ? t('العدد غير متاح', 'Count unavailable')
        : '$value ${t(unitAr, unitEn)}';

    // The shell mounts a page body without a Material ancestor of its own,
    // and a field without one asserts. The page owns its surface.
    return Material(
      // The workspace paints the ground (canvas plus the web's two glows);
      // this Material exists to give fields an ancestor, not to fill.
      color: Colors.transparent,
      child: FinancePageBody(
      eyebrow: t('مركز القيادة', 'Command Center'),
      title: t('الموارد البشرية', 'Human Resources'),
      description: t(
        'الأقسام والموظفون والصلاحيات والوصول إلى النظام — متصلة ببقية نظام ERP، وليست وحدة منعزلة.',
        'Departments, people, permissions and system access - part of the ERP, not a separate module.',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: () => unawaited(_load()),
      descriptionLines: 2,
      children: [
        if (_loading && _departments == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: DesktopTokens.accent),
            ),
          )
        else
          HrTileGrid(
            tiles: [
              HrTile(
                title: t('البصمة', 'Attendance'),
                description: t(
                  'بصمة الحضور والانصراف من هنا مباشرة.',
                  'Check in and out straight from here.',
                ),
                footer: t('الحضور والانصراف', 'Check-in and check-out'),
                onPressed: () => widget.onOpen('/attendance'),
              ),
              HrTile(
                title: t('الأقسام', 'Departments'),
                description: t(
                  'الهيكل التنظيمي — من يتبع لمن، وأي الأدوار تنتمي إلى أي قسم.',
                  'The structure - who reports where, and which roles belong to which department.',
                ),
                footer: departmentCount == null
                    ? t('العدد غير متاح', 'Count unavailable')
                    : '${activeDepartments ?? departmentCount} / $departmentCount ${t('قسم', 'departments')}',
                onPressed: () => widget.onOpen('/organization/departments'),
              ),
              HrTile(
                title: t('الموظفون', 'People'),
                description: t(
                  'سجلات الموظفين: المسمى الوظيفي، الدور، القسم، وحالة الحساب.',
                  'Employee records: job title, role, department and account state.',
                ),
                footer: count(_people, 'موظف', 'people'),
                onPressed: () => widget.onOpen('/employees'),
              ),
              HrTile(
                title: t('إدارة الصلاحيات', 'Permission management'),
                description: t(
                  'عرض موحّد لدور/مستوى الموظف، وحالة المسؤول التقني، والأذونات المالية، وتجاوزات مساحة العمل.',
                  'One view of a person\u2019s role and level, the money tools, and workspace overrides.',
                ),
                footer: t(
                  'الدور · النطاق · التكليف',
                  'Role · scope · assignment',
                ),
              ),
              HrTile(
                title: t('الحسابات وصلاحيات النظام', 'Accounts and system access'),
                description: t(
                  'أي الموظفين يملكون بيانات اعتماد للدخول، وحالة المسؤول التقني عبر الشركة.',
                  'Who holds a sign-in, and the technical administrator state across the company.',
                ),
                footer: count(_people, 'موظف', 'people'),
              ),
            ],
          ),
      ],
      ),
    );
  }
}
