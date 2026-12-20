// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../hr/hr_widgets.dart';
import 'control_panel_kit_a.dart';

/// الصلاحيات المالية: one user's money permissions, built the way the web's
/// `/finance/permissions` builds it.
///
/// `GET /internal/users/{id}/financial-permissions` reads the grants and
/// `PUT` with `{permission_codes: [...]}` writes them back. The fourteen codes
/// are the server's own list, printed as the web prints them: the code itself,
/// not a second name for it.
class FinancialPermissionsPage extends StatefulWidget {
  const FinancialPermissionsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<FinancialPermissionsPage> createState() =>
      _FinancialPermissionsPageState();
}

class _FinancialPermissionsPageState extends State<FinancialPermissionsPage> {
  /// The permission codes the server accepts, in the order the web lists them.
  static const _codes = <String>[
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

  final _userId = TextEditingController(text: '0');
  bool _loading = false;
  bool _saving = false;
  String? _note;
  int? _loadedFor;
  Set<String> _granted = {};

  @override
  void dispose() {
    _userId.dispose();
    super.dispose();
  }

  Future<void> _load(String Function(String, String) t) async {
    final id = int.tryParse(_userId.text.trim());
    if (id == null || _loading) return;
    setState(() {
      _loading = true;
      _note = null;
    });
    final result = await widget.api.get(
      '/internal/users/$id/financial-permissions',
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.ok) {
        _loadedFor = id;
        _granted = {
          for (final code
              in (result.map?['permission_codes'] as List?) ?? const [])
            '$code',
        };
      } else {
        _loadedFor = null;
        _granted = {};
        _note = cpFailure(
          result,
          t('صلاحيات المستخدم', 'the user permissions'),
          rtl: Directionality.of(context) == TextDirection.rtl,
        );
      }
    });
  }

  Future<void> _save(String Function(String, String) t) async {
    final id = _loadedFor;
    if (id == null || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final result = await widget.api.put(
      '/internal/users/$id/financial-permissions',
      body: {'permission_codes': _granted.toList()..sort()},
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = result.ok
          ? t('تم حفظ الصلاحيات الممنوحة.', 'Granted permissions saved.')
          : cpFailure(
              result,
              t('الصلاحيات', 'the permissions'),
              rtl: Directionality.of(context) == TextDirection.rtl,
            );
    });
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;

    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
        eyebrow: t('الدفعة 12', 'Release 12'),
        title: t('الصلاحيات المالية', 'Financial Permissions'),
        description: t(
          'صلاحية المالية مستقلة عن الدور التشغيلي (المخطط 35.8) -- امنح كل مستخدم ما يحتاجه فعلًا فقط. المسؤول التقني يملك وصولًا كاملًا دائمًا بغض النظر عن المنح.',
          'Financial permission is separate from the operational role (blueprint §8.3) — give each user only what they actually need. The technical administrator always has full access whatever the grants say.',
        ),
        descriptionLines: 2,
        children: [
          if (_note != null) ...[
            HrNote(_note!, color: DesktopTokens.accent),
            const SizedBox(height: DesktopTokens.space16),
          ],
          FinancePanel(
            eyebrow: t('بحث', 'Search'),
            title: t(
              'عرض أو تعديل صلاحيات مستخدم',
              'View or edit a user’s permissions',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CpField(
                  label: t('معرّف المستخدم', 'User id'),
                  controller: _userId,
                  number: true,
                  onSubmitted: (_) => unawaited(_load(t)),
                ),
                const SizedBox(height: DesktopTokens.space16),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FinanceButton(
                    label: _loading
                        ? t('جارٍ التحميل...', 'Loading...')
                        : t('تحميل الصلاحيات', 'Load permissions'),
                    onPressed: _loading ? null : () => unawaited(_load(t)),
                  ),
                ),
              ],
            ),
          ),
          // The web draws nothing under the button until a user is loaded:
          // its own page at user 0, before the load, is an empty page, not an
          // empty card. So the panel itself is absent until then.
          if (_loadedFor != null) ...[
            const SizedBox(height: DesktopTokens.space20),
            FinanceSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The web lays the fourteen codes out in two columns.
                  for (var row = 0; row < (_codes.length / 2).ceil(); row++)
                    Row(
                      children: [
                        for (var column = 0; column < 2; column++)
                          Expanded(
                            child:
                                row + column * (_codes.length / 2).ceil() <
                                    _codes.length
                                ? CheckboxListTile(
                                    value: _granted.contains(
                                      _codes[row +
                                          column * (_codes.length / 2).ceil()],
                                    ),
                                    onChanged: (checked) => setState(() {
                                      final code =
                                          _codes[row +
                                              column *
                                                  (_codes.length / 2).ceil()];
                                      if (checked == true) {
                                        _granted.add(code);
                                      } else {
                                        _granted.remove(code);
                                      }
                                    }),
                                    dense: true,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      _codes[row +
                                          column * (_codes.length / 2).ceil()],
                                      style: const TextStyle(
                                        color: DesktopTokens.ink,
                                        fontSize: 14,
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                  const SizedBox(height: DesktopTokens.space16),
                  const SizedBox(height: DesktopTokens.space16),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FinanceButton(
                      label: _saving
                          ? t('جارٍ الحفظ...', 'Saving...')
                          : t(
                              'حفظ الصلاحيات الممنوحة',
                              'Save granted permissions',
                            ),
                      onPressed: _saving || _loadedFor == null
                          ? null
                          : () => unawaited(_save(t)),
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
