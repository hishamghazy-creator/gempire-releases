// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import 'hr_data.dart';
import 'hr_widgets.dart';

/// The person's own card, in the web's order: who you are, then the salary,
/// then the payslips.
///
/// Everything here is the server's answer to `/internal/employee-card/me`,
/// which already applies the permission rule about which of these blocks a
/// person may see. The page never decides that for itself: a block that is not
/// in `visible_fields` is not drawn, and an empty block says it is empty
/// instead of showing a zero that looks like a number.
class MyCardPage extends StatefulWidget {
  const MyCardPage({super.key, required this.api});

  final PageApi api;

  @override
  State<MyCardPage> createState() => _MyCardPageState();
}

class _MyCardPageState extends State<MyCardPage> {
  EmployeeCard? _card;
  bool _loading = true;
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get('/internal/employee-card/me');
    if (!mounted) return;
    setState(() {
      _card = result.ok ? EmployeeCard.fromJson(result.json) : null;
      _missing = !result.ok;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final card = _card;

    // The shell mounts a page body without a Material ancestor of its own,
    // and a field without one asserts. The page owns its surface.
    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
      eyebrow: t('الموارد البشرية', 'Human Resources'),
      title: t('كارت الموظف', 'Employee card'),
      description: t(
        'ملفك الوظيفي: الراتب، كشوف الرواتب، المكافآت، الخصومات والسلف.',
        'Your file: salary, payslips, bonuses, deductions and advances.',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: () => unawaited(_load()),
      descriptionLines: 2,
      children: [
        if (_loading && card == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: DesktopTokens.accent),
            ),
          )
        else if (_missing)
          HrPanel(
            child: HrEmpty(
              t(
                'مش قادرين نقرأ كارت الموظف دلوقتي.',
                'The employee card could not be read right now.',
              ),
            ),
          )
        else if (card != null) ...[
          HrPanel(
            child: Row(
              children: [
                _Initials(name: card.name),
                const SizedBox(width: DesktopTokens.space20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.name,
                        style: const TextStyle(
                          color: DesktopTokens.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (card.jobTitle.isNotEmpty) card.jobTitle,
                          if (card.departmentName.isNotEmpty)
                            card.departmentName,
                          if (card.roleName.isNotEmpty) card.roleName,
                        ].join(' · '),
                        style: const TextStyle(
                          color: DesktopTokens.secondary,
                          fontSize: 13.5,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // One label, one value, both the table's own words:
                      // `Hire date` and `Not assigned yet`. A third sentence
                      // saying the same thing is a string nobody can match.
                      Text(
                        '${t('تاريخ التعيين', 'Hire date')}: '
                        '${card.joinedAt.isEmpty ? t('لم يتم التعيين بعد', 'Not assigned yet') : hrLongDay(card.joinedAt)}',
                        style: const TextStyle(
                          color: DesktopTokens.meta,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                HrPill(
                  card.isActive
                      ? t('نشط', 'active')
                      : t('غير نشط', 'inactive'),
                  color: card.isActive
                      ? DesktopTokens.success
                      : DesktopTokens.danger,
                ),
              ],
            ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          HrSectionHeading(t('الراتب', 'Salary')),
          HrPanel(
            title: t('الراتب الحالي', 'Current salary'),
            child: card.salary == null
                ? HrEmpty(t('لم يُسجَّل راتب بعد.', 'No salary recorded yet.'))
                : Text(
                    card.salary!,
                    style: const TextStyle(
                      color: DesktopTokens.accent,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          HrSectionHeading(t('الرواتب', 'Payroll')),
          HrPanel(
            title: t('كشوف الرواتب', 'Payslips'),
            child: card.payrollCount == 0
                ? HrEmpty(
                    t('لا توجد كشوف رواتب بعد.', 'No payslips yet.'),
                  )
                : HrRow(
                    title: t('كشوف الرواتب', 'Payslips'),
                    trailing: '${card.payrollCount}',
                  ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          HrPanel(
            title: t('المكافآت والخصومات والسلف', 'Bonuses, deductions and advances'),
            child: Column(
              children: [
                HrRow(
                  title: t('المكافآت', 'Bonuses'),
                  trailing: '${card.bonusCount}',
                ),
                HrRow(
                  title: t('الخصومات', 'Deductions'),
                  trailing: '${card.deductionCount}',
                ),
                HrRow(
                  title: t('السلف', 'Advances'),
                  trailing: '${card.advanceCount}',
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

class _Initials extends StatelessWidget {
  const _Initials({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final initials = parts.isEmpty
        ? '?'
        : parts.take(2).map((p) => p.isEmpty ? '' : p[0]).join();
    return Container(
      width: 62,
      height: 62,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: DesktopTokens.accentSoft,
        border: Border.all(color: DesktopTokens.accent.withValues(alpha: 0.4)),
      ),
      child: Text(
        initials,
        style: const TextStyle(
          color: DesktopTokens.accent,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
