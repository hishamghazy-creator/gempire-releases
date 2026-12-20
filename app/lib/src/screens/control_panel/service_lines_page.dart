// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_widgets.dart';
import '../hr/hr_data.dart';
import '../hr/hr_widgets.dart';

/// خطوط الخدمة: the company's service lines, built the way the web's
/// `/control-panel/service-lines` builds it.
///
/// The list, the create form, the rename, the active switch and the department
/// mappings all go to the endpoints the web itself calls, with the bodies the
/// server's own schema accepts:
/// `POST /service-lines {name}`, `PATCH /service-lines/{id} {name}`,
/// `PATCH /service-lines/{id}/status {status}`, and
/// `PUT /service-lines/{id}/department-mappings [{department_id}]`.
class ServiceLinesPage extends StatefulWidget {
  const ServiceLinesPage({super.key, required this.api});

  final PageApi api;

  @override
  State<ServiceLinesPage> createState() => _ServiceLinesPageState();
}

class _ServiceLine {
  const _ServiceLine({required this.id, required this.name, required this.status});

  final int id;
  final String name;
  final String status;

  bool get isActive => status == 'active';

  static _ServiceLine fromJson(Object? json) {
    final map = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
    return _ServiceLine(
      id: map['service_line_id'] is int ? map['service_line_id'] as int : 0,
      name: '${map['name'] ?? ''}',
      status: '${map['status'] ?? ''}',
    );
  }
}

class _ServiceLinesPageState extends State<ServiceLinesPage> {
  final _newName = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _note;
  List<_ServiceLine>? _lines;
  List<DepartmentRow>? _departments;

  /// The line whose name is being edited, and the text in its field.
  int? _editing;
  final _editName = TextEditingController();

  /// The line whose department mappings are open, and the chosen departments.
  int? _mappingFor;
  Set<int> _mapping = {};
  bool _mappingLoading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant ServiceLinesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) unawaited(_load());
  }

  @override
  void dispose() {
    _newName.dispose();
    _editName.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      widget.api.get('/service-lines'),
      widget.api.get('/departments'),
    ]);
    if (!mounted) return;
    final lines = results[0];
    final departments = results[1];
    setState(() {
      _lines = lines.list == null
          ? null
          : [for (final row in lines.list!) _ServiceLine.fromJson(row)];
      _departments = departments.list == null
          ? null
          : [for (final row in departments.list!) DepartmentRow.fromJson(row)];
      _loading = false;
      if (!lines.ok) _note = _failure(lines, 'خطوط الخدمة');
    });
  }

  String _failure(ApiResult result, String what) => switch (result.kind) {
    ApiResultKind.offline => 'لا يوجد اتصال. تعذّر تحميل $what.',
    ApiResultKind.unauthorized => 'الجلسة انتهت. سجّل الدخول تاني.',
    ApiResultKind.notFound => '$what مش موجودة على السيرفر.',
    _ => 'السيرفر رفض الطلب${result.status == null ? '' : ' (${result.status})'}.',
  };

  Future<void> _create(String Function(String, String) t) async {
    final name = _newName.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final result = await widget.api.post('/service-lines', body: {'name': name});
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = result.ok
          ? t('تم إنشاء خط الخدمة.', 'Service line created.')
          : result.message ?? _failure(result, t('خط الخدمة', 'the service line'));
    });
    if (result.ok) {
      _newName.clear();
      await _load();
    }
  }

  Future<void> _rename(_ServiceLine line, String Function(String, String) t) async {
    final name = _editName.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final result = await widget.api.patch('/service-lines/${line.id}', body: {'name': name});
    if (!mounted) return;
    setState(() {
      _saving = false;
      _editing = null;
      _note = result.ok
          ? t('تم تعديل الاسم.', 'Name changed.')
          : result.message ?? _failure(result, t('خط الخدمة', 'the service line'));
    });
    if (result.ok) await _load();
  }

  Future<void> _setStatus(_ServiceLine line, String status, String Function(String, String) t) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final result = await widget.api.patch('/service-lines/${line.id}/status', body: {'status': status});
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = result.ok
          ? status == 'active'
                ? t('تم تفعيل خط الخدمة.', 'Service line activated.')
                : t('تم تعطيل خط الخدمة.', 'Service line deactivated.')
          : result.message ?? _failure(result, t('خط الخدمة', 'the service line'));
    });
    if (result.ok) await _load();
  }

  Future<void> _openMappings(_ServiceLine line) async {
    setState(() {
      _mappingFor = line.id;
      _mapping = {};
      _mappingLoading = true;
    });
    final result = await widget.api.get('/service-lines/${line.id}/department-mappings');
    if (!mounted || _mappingFor != line.id) return;
    setState(() {
      _mappingLoading = false;
      _mapping = {
        for (final row in result.list ?? const [])
          if (row is Map && row['department_id'] is int) row['department_id'] as int,
      };
    });
  }

  Future<void> _saveMappings(String Function(String, String) t) async {
    final id = _mappingFor;
    if (id == null || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final result = await widget.api.put(
      '/service-lines/$id/department-mappings',
      body: [
        for (final departmentId in _mapping) {'department_id': departmentId},
      ],
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result.ok) _mappingFor = null;
      _note = result.ok
          ? t('تم حفظ التخصيصات.', 'Mappings saved.')
          : result.message ?? _failure(result, t('التخصيصات', 'the mappings'));
    });
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;
    final lines = _lines;
    final departments = _departments ?? const <DepartmentRow>[];

    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
        eyebrow: t('لوحة التحكم', 'Control Panel'),
        title: t('خطوط الخدمة', 'Service Lines'),
        description: t(
          'قائمة خطوط خدمات G-Empire، والأقسام المرتبطة بكل خط. الربط ده استرشادي: بيساعد في تصفية الاختيارات جوه مساحة العمل، ومدير الحساب لسه بيحدد القسم لكل مرحلة بنفسه.',
          'The company’s service lines and the departments related to each one. The link is a guide: it narrows the choices inside the workspace, and the account manager still chooses the department for each stage.',
        ),
        descriptionLines: 2,
        refreshLabel: _loading ? t('جارٍ التحديث...', 'Refreshing...') : t('تحديث', 'Refresh'),
        onRefresh: _loading ? null : () => unawaited(_load()),
        children: [
          if (_note != null) ...[
            HrNote(_note!, color: DesktopTokens.accent),
            const SizedBox(height: DesktopTokens.space16),
          ],
          FinancePanel(
            eyebrow: t('جديد', 'New'),
            title: t('إضافة خط خدمة', 'Add a service line'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FinanceField(
                  label: t('الاسم', 'Name'),
                  controller: _newName,
                ),
                const SizedBox(height: DesktopTokens.space16),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FinanceButton(
                    label: _saving
                        ? t('جارٍ الحفظ...', 'Saving...')
                        : t('إنشاء خط خدمة', 'Create service line'),
                    onPressed: _saving ? null : () => unawaited(_create(t)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          FinanceSurface(
            child: _loading && lines == null
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: CircularProgressIndicator(color: DesktopTokens.accent),
                    ),
                  )
                : lines == null
                ? HrEmpty(t('تعذّر تحميل خطوط الخدمة.', 'Could not load the service lines.'))
                : lines.isEmpty
                ? FinanceEmptyState(
                    eyebrow: t('لسه مفيش', 'Nothing yet'),
                    title: t('مفيش خطوط خدمة', 'No service lines'),
                    description: t(
                      'أضف أول خط خدمة من الفورم اللي فوق.',
                      'Add the first service line with the form above.',
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(DesktopTokens.column),
                      columns: [
                        DataColumn(label: Text(t('خط الخدمة', 'Service line'))),
                        DataColumn(label: Text(t('الحالة', 'Status'))),
                        DataColumn(label: Text(t('', ''))),
                      ],
                      rows: [
                        for (final line in lines)
                          DataRow(
                            cells: [
                              DataCell(
                                _editing == line.id
                                    ? SizedBox(
                                        width: 260,
                                        child: TextField(
                                          controller: _editName,
                                          autofocus: true,
                                          style: const TextStyle(
                                            color: DesktopTokens.ink,
                                            fontSize: 14,
                                          ),
                                          onSubmitted: (_) => unawaited(_rename(line, t)),
                                        ),
                                      )
                                    : Text(
                                        line.name,
                                        style: const TextStyle(
                                          color: DesktopTokens.ink,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                              ),
                              DataCell(
                                HrPill(
                                  line.isActive
                                      ? t('نشط', 'Active')
                                      : t('معطّل', 'Inactive'),
                                  color: line.isActive
                                      ? DesktopTokens.success
                                      : DesktopTokens.meta,
                                ),
                              ),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_editing == line.id) ...[
                                      FinanceButton(
                                        label: t('حفظ', 'Save'),
                                        onPressed: _saving
                                            ? null
                                            : () => unawaited(_rename(line, t)),
                                      ),
                                      const SizedBox(width: DesktopTokens.space8),
                                      FinanceButton(
                                        label: t('إلغاء', 'Cancel'),
                                        onPressed: () => setState(() => _editing = null),
                                      ),
                                    ] else ...[
                                      FinanceButton(
                                        label: t('تعديل', 'Edit'),
                                        onPressed: () => setState(() {
                                          _editing = line.id;
                                          _editName.text = line.name;
                                        }),
                                      ),
                                      const SizedBox(width: DesktopTokens.space8),
                                      FinanceButton(
                                        label: t('إدارة التخصيصات', 'Manage mappings'),
                                        onPressed: () => unawaited(_openMappings(line)),
                                      ),
                                      const SizedBox(width: DesktopTokens.space8),
                                      FinanceButton(
                                        label: line.isActive
                                            ? t('تعطيل', 'Deactivate')
                                            : t('تفعيل', 'Activate'),
                                        onPressed: _saving
                                            ? null
                                            : () => unawaited(
                                                _setStatus(
                                                  line,
                                                  line.isActive ? 'inactive' : 'active',
                                                  t,
                                                ),
                                              ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
          ),
          if (_mappingFor != null) ...[
            const SizedBox(height: DesktopTokens.space20),
            FinancePanel(
              eyebrow: t('المعمول بها', 'Applicable'),
              title: t('الأقسام', 'Departments'),
              trailing: FinanceButton(
                label: t('إغلاق', 'Close'),
                onPressed: () => setState(() => _mappingFor = null),
              ),
              child: _mappingLoading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CircularProgressIndicator(color: DesktopTokens.accent),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final department in departments)
                          CheckboxListTile(
                            value: _mapping.contains(department.id),
                            onChanged: (checked) => setState(() {
                              if (checked == true) {
                                _mapping.add(department.id);
                              } else {
                                _mapping.remove(department.id);
                              }
                            }),
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              department.name,
                              style: const TextStyle(
                                color: DesktopTokens.ink,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        const SizedBox(height: DesktopTokens.space12),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FinanceButton(
                            label: t('Save mappings', 'Save mappings'),
                            onPressed: _saving ? null : () => unawaited(_saveMappings(t)),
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
