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

  // The four cards under the salary: what the person can ask for, and the
  // three lists of what the company has recorded for them. All four are the
  // web's own cards, in the web's order.
  List<LatePermissionRow> _late = const [];
  List<PayslipRow> _payslips = const [];
  List<PenaltyRow> _penalties = const [];
  bool _listsLoading = true;

  bool _askPermission = false;
  bool _askLeave = false;
  bool _sending = false;
  String? _askMessage;
  final _permDay = TextEditingController();
  final _permMinutes = TextEditingController();
  final _permReason = TextEditingController();
  final _leaveStart = TextEditingController();
  final _leaveEnd = TextEditingController();
  final _leaveReason = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _permDay.dispose();
    _permMinutes.dispose();
    _permReason.dispose();
    _leaveStart.dispose();
    _leaveEnd.dispose();
    _leaveReason.dispose();
    super.dispose();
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
    final card = _card;
    if (card != null) await _loadLists(card.userId);
  }

  /// The three lists the web reads for this page, each from the endpoint the
  /// web reads it from: the person's lateness permissions, their own payslips,
  /// and the penalties recorded against them.
  Future<void> _loadLists(int userId) async {
    setState(() => _listsLoading = true);
    final late = await widget.api.get(
      '/hr/late-permissions',
      query: {'user_id': '$userId'},
    );
    final payslips = await widget.api.get('/hr/payslips/mine');
    final penalties = await widget.api.get(
      '/hr/penalties',
      query: {'user_id': '$userId'},
    );
    if (!mounted) return;
    setState(() {
      _late = late.ok ? LatePermissionRow.listFromJson(late.json) : const [];
      _payslips = payslips.ok
          ? PayslipRow.listFromJson(payslips.json)
          : const [];
      _penalties = penalties.ok
          ? PenaltyRow.listFromJson(penalties.json)
          : const [];
      _listsLoading = false;
    });
  }

  /// «طلب إذن»: a lateness permission, which the web only accepts from the
  /// next day on. The day is sent as the server writes it, with the minutes and
  /// the person's own note.
  Future<void> _sendPermission() async {
    final day = _permDay.text.trim();
    final minutes = int.tryParse(_permMinutes.text.trim());
    if (day.isEmpty || minutes == null || minutes <= 0 || _sending) return;
    setState(() {
      _sending = true;
      _askMessage = null;
    });
    final result = await widget.api.post(
      '/hr/late-permissions/request',
      body: {
        'day': day,
        'minutes': minutes,
        if (_permReason.text.trim().isNotEmpty)
          'note': _permReason.text.trim(),
      },
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _askMessage = result.kind == ApiResultKind.ok
          ? _t2(
              'تم إرسال الطلب. بيستنى موافقة.',
              'Request sent. It waits for approval.',
            )
          : _t2(
              'تعذّر إرسال الطلب. راجع البيانات وجرّب تاني.',
              'The request could not be sent. Check the details and try again.',
            );
      if (result.kind == ApiResultKind.ok) {
        _permDay.clear();
        _permMinutes.clear();
        _permReason.clear();
        _askPermission = false;
      }
    });
    if (result.kind == ApiResultKind.ok) {
      final card = _card;
      if (card != null) await _loadLists(card.userId);
    }
  }

  /// «اطلب إجازة»: the leave request the web files with the same four fields.
  Future<void> _sendLeave() async {
    final start = _leaveStart.text.trim();
    if (start.isEmpty || _sending) return;
    final end = _leaveEnd.text.trim().isEmpty
        ? start
        : _leaveEnd.text.trim();
    setState(() {
      _sending = true;
      _askMessage = null;
    });
    final result = await widget.api.post(
      '/hr/leave',
      body: {
        'start_date': start,
        'end_date': end,
        if (_leaveReason.text.trim().isNotEmpty)
          'reason': _leaveReason.text.trim(),
        'kind': 'regular',
      },
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _askMessage = result.kind == ApiResultKind.ok
          ? _t2(
              'تم إرسال الطلب. بيستنى موافقة.',
              'Request sent. It waits for approval.',
            )
          : _t2(
              'تعذّر إرسال الطلب. راجع البيانات وجرّب تاني.',
              'The request could not be sent. Check the details and try again.',
            );
      if (result.kind == ApiResultKind.ok) {
        _leaveStart.clear();
        _leaveEnd.clear();
        _leaveReason.clear();
        _askLeave = false;
      }
    });
    if (result.kind == ApiResultKind.ok) {
      final card = _card;
      if (card != null) await _loadLists(card.userId);
    }
  }

  String _t2(String ar, String en) =>
      Directionality.of(context) == TextDirection.rtl ? ar : en;

  /// The four cards, in the web's order, under the salary and payslip panels.
  List<Widget> _requestCards(String Function(String, String) t) => [
    HrPanel(
      eyebrow: t('الطلبات', 'Requests'),
      title: t('اطلب حاجة', 'Ask for something'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            children: [
              HrGoldButton(
                label: t('طلب إذن', 'Permission request'),
                height: 40,
                onPressed: () => setState(() {
                  _askPermission = !_askPermission;
                  _askLeave = false;
                  _askMessage = null;
                }),
              ),
              HrGoldButton(
                label: t('اطلب إجازة', 'Leave request'),
                height: 40,
                onPressed: () => setState(() {
                  _askLeave = !_askLeave;
                  _askPermission = false;
                  _askMessage = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space16),
          HrNote(
            t(
              'إذن التأخير لازم يتطلب قبلها بيوم على الأقل. مش ينفع في نفس اليوم.',
              'A lateness permission must be asked for at least a day ahead. It cannot be for today.',
            ),
          ),
          if (_askMessage != null) ...[
            const SizedBox(height: DesktopTokens.space12),
            Text(
              _askMessage!,
              style: const TextStyle(
                fontSize: 13,
                color: DesktopTokens.accent,
              ),
            ),
          ],
          if (_askPermission) ...[
            const SizedBox(height: DesktopTokens.space16),
            Wrap(
              spacing: DesktopTokens.space12,
              runSpacing: DesktopTokens.space12,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 180,
                  child: FinanceField(
                    label: t('اليوم', 'Day'),
                    controller: _permDay,
                  ),
                ),
                SizedBox(
                  width: 140,
                  child: FinanceField(
                    label: t('الدقايق', 'Minutes'),
                    controller: _permMinutes,
                    number: true,
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: FinanceField(
                    label: t('السبب (اختياري)', 'Reason (optional)'),
                    controller: _permReason,
                  ),
                ),
                HrGoldButton(
                  label: _sending
                      ? t('جارٍ الإرسال...', 'Sending...')
                      : t('ابعت الطلب', 'Send the request'),
                  onPressed: _sending ? null : _sendPermission,
                ),
              ],
            ),
          ],
          if (_askLeave) ...[
            const SizedBox(height: DesktopTokens.space16),
            Wrap(
              spacing: DesktopTokens.space12,
              runSpacing: DesktopTokens.space12,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 180,
                  child: FinanceField(
                    label: t('من', 'From'),
                    controller: _leaveStart,
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: FinanceField(
                    label: t('إلى', 'To'),
                    controller: _leaveEnd,
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: FinanceField(
                    label: t('السبب (اختياري)', 'Reason (optional)'),
                    controller: _leaveReason,
                  ),
                ),
                HrGoldButton(
                  label: _sending
                      ? t('جارٍ الإرسال...', 'Sending...')
                      : t('ابعت الطلب', 'Send the request'),
                  onPressed: _sending ? null : _sendLeave,
                ),
              ],
            ),
          ],
        ],
      ),
    ),
    const SizedBox(height: DesktopTokens.space20),
    HrPanel(
      title: t('أذونات التأخير بتاعتي', 'My lateness permissions'),
      child: _listsLoading
          ? HrEmpty(t('جارٍ التحميل...', 'Loading...'))
          : _late.isEmpty
          ? HrEmpty(t('لا يوجد شيء مسجل.', 'Nothing recorded.'))
          : Column(
              children: [
                for (final row in _late)
                  HrRow(
                    title: hrDay(row.day),
                    subtitle: row.note,
                    trailing: hrMinutes(row.minutes),
                    pill: HrPill(
                      _permissionStatus(row.status, t),
                      color: row.status == 'approved'
                          ? DesktopTokens.success
                          : row.status == 'rejected'
                          ? DesktopTokens.danger
                          : DesktopTokens.warning,
                    ),
                  ),
              ],
            ),
    ),
    const SizedBox(height: DesktopTokens.space20),
    HrPanel(
      eyebrow: t('الرواتب', 'Payroll'),
      // No key for "My payslips" exists in the web's Arabic table - searching
      // it for قسائم returns nothing - so this title is the live page's own
      // rendered string, copied from it on 2026-12-19. There is no key to look
      // for; if the razor ever grows one, that key becomes the authority.
      title: t('قسائم مرتبي الشهرية', 'My monthly payslips'),
      child: _listsLoading
          ? HrEmpty(t('جارٍ التحميل...', 'Loading...'))
          : _payslips.isEmpty
          ? HrEmpty(t('لا توجد كشوف رواتب بعد.', 'No payslips yet.'))
          : Column(
              children: [
                for (final row in _payslips)
                  HrRow(
                    title: row.period,
                    trailing: row.net,
                    pill: row.status.isEmpty
                        ? null
                        : HrPill(row.status, color: DesktopTokens.success),
                  ),
              ],
            ),
    ),
    const SizedBox(height: DesktopTokens.space20),
    HrPanel(
      eyebrow: t('ملف الموارد البشرية', 'HR file'),
      title: t('جزاءاتي', 'My penalties'),
      child: _listsLoading
          ? HrEmpty(t('جارٍ التحميل...', 'Loading...'))
          : _penalties.isEmpty
          ? HrEmpty(t('لا يوجد شيء مسجل.', 'Nothing recorded.'))
          : Column(
              children: [
                for (final row in _penalties)
                  HrRow(
                    title: hrDay(row.day),
                    subtitle: row.memo ?? (row.kind.isEmpty ? null : row.kind),
                    trailing: row.days.isEmpty
                        ? ''
                        : '${row.days} ${t('يوم', 'days')}',
                  ),
              ],
            ),
    ),
  ];

  String _permissionStatus(
    String status,
    String Function(String, String) t,
  ) => switch (status) {
    'approved' => t('تمت الموافقة', 'Approved'),
    'rejected' || 'declined' => t('مرفوض', 'Rejected'),
    'cancelled' => t('ملغية', 'Cancelled'),
    _ => t('قيد الانتظار', 'Waiting'),
  };

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final card = _card;

    // The shell mounts a page body without a Material ancestor of its own,
    // and a field without one asserts. The page owns its surface.
    return Material(
      // The workspace paints the ground (canvas plus the web's two glows);
      // this Material exists to give fields an ancestor, not to fill.
      color: Colors.transparent,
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
          // The person's own card is an employee record: with no line it is
          // either the copy on this machine or nothing yet, and the shared
          // body says which. "Could not be read right now" reports a failure
          // nobody saw.
          OfflineScope.isOffline(context)
              ? OfflineEmptyBody(arabic: rtl, kind: OfflineClass.carried)
              : HrPanel(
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
          const SizedBox(height: DesktopTokens.space20),
          ..._requestCards(t),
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
