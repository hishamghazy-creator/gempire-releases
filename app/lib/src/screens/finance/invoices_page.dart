// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import 'finance_reader.dart';
import 'finance_dropdown.dart';
import 'finance_widgets.dart';
import 'invoice_data.dart';

/// Body for /finance/invoices. The shell owns route and session changes.
class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key, required this.api, this.onUnauthorized});

  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  final _client = TextEditingController(text: '0');
  final _project = TextEditingController(text: '0');
  final _currency = TextEditingController(text: 'USD');
  final _reader = FinanceReader<(ApiResult, InvoiceList?)>();

  String _filter = '';
  ApiResult? _writeFailure;
  int _refreshRevision = 0;
  bool _submitting = false;
  bool _invalidDraft = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant InvoicesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.api, oldWidget.api)) return;
    _reader.clear();
    _client.text = '0';
    _project.text = '0';
    _currency.text = 'USD';
    _filter = '';
    _submitting = false;
    _invalidDraft = false;
    _writeFailure = null;
    _refresh();
  }

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  Future<void> _refresh() async {
    final api = widget.api;
    final status = _filter;
    final revision = ++_refreshRevision;
    await _reader.load(() async {
      final result = await api.get(
        '/invoices',
        query: {if (status.isNotEmpty) 'status': status},
      );
      final data = result.kind == ApiResultKind.ok
          ? InvoiceList.fromJson(result.json)
          : null;
      return (result, data);
    });
    if (mounted &&
        identical(widget.api, api) &&
        _refreshRevision == revision &&
        _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  Future<void> _create() async {
    if (_submitting || _reader.value?.$1.kind == ApiResultKind.locked) return;
    final clientId = int.tryParse(_client.text.trim());
    final projectId = int.tryParse(_project.text.trim());
    final currency = _currency.text.trim();
    if (clientId == null ||
        clientId <= 0 ||
        projectId == null ||
        projectId <= 0 ||
        currency.isEmpty) {
      setState(() {
        _invalidDraft = true;
        _writeFailure = null;
      });
      return;
    }
    final api = widget.api;
    setState(() {
      _submitting = true;
      _invalidDraft = false;
      _writeFailure = null;
    });
    final result = await api.post(
      '/invoices',
      body: {
        'client_id': clientId,
        'project_id': projectId,
        'currency': currency,
      },
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _submitting = false;
      if (result.kind != ApiResultKind.ok) _writeFailure = result;
    });
    if (result.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
    if (result.kind == ApiResultKind.ok) await _refresh();
  }

  @override
  void dispose() {
    _reader.dispose();
    _client.dispose();
    _project.dispose();
    _currency.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final result = _reader.value?.$1;
      if (result?.kind == ApiResultKind.locked ||
          result?.kind == ApiResultKind.unauthorized ||
          result?.status == 403 ||
          _writeFailure?.kind == ApiResultKind.locked ||
          _writeFailure?.kind == ApiResultKind.unauthorized) {
        return const SizedBox.shrink();
      }
      final refreshing = _reader.status == FinanceReadStatus.loading;
      return FinancePageBody(
        eyebrow: _t('الدفعة 12', 'Batch 12'),
        title: _t('الفواتير', 'Invoices'),
        description: _t(
          'مسودة ← صادرة ← مدفوعة جزئيًا ← مدفوعة. التأخر يُحسب لحظيًا ولا يُخزَّن. تُضبط الحالة «مدفوعة» تلقائيًا عندما يصل الرصيد المستحق إلى صفر.',
          'Draft → Issued → Partially Paid → Paid. Overdue is computed live, never stored. Paid is set automatically once Outstanding Balance reaches zero.',
        ),
        descriptionLines: 2,
        refreshLabel: refreshing
            ? _t('جارٍ التحديث...', 'Refreshing...')
            : _t('تحديث', 'Refresh'),
        onRefresh: refreshing ? null : _refresh,
        children: [
          FinancePanel(
            eyebrow: _t('فاتورة جديدة', 'New Invoice'),
            title: _t('إنشاء مسودة', 'Create a Draft'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FinanceFormGrid(
                  fields: [
                    FinanceField(
                      label: _t('معرّف العميل', 'Client ID'),
                      controller: _client,
                      number: true,
                    ),
                    FinanceField(
                      label: _t('معرّف المشروع', 'Project ID'),
                      controller: _project,
                      number: true,
                    ),
                    FinanceField(
                      label: _t('العملة', 'Currency'),
                      controller: _currency,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FinanceButton(
                    label: _submitting
                        ? _t('جارٍ الإنشاء...', 'Creating...')
                        : _t('إنشاء مسودة فاتورة', 'Create Draft Invoice'),
                    onPressed:
                        _submitting || result?.kind == ApiResultKind.offline
                        ? null
                        : _create,
                  ),
                ),
                if (_invalidDraft)
                  Text(
                    _t(
                      'أدخل معرّف العميل والمشروع والعملة.',
                      'Enter the client ID, project ID and currency.',
                    ),
                  ),
                if (_writeFailure case final failure?)
                  Text(_errorText(failure)),
              ],
            ),
          ),
          _buildList(result, _reader.value?.$2, refreshing),
        ],
      );
    },
  );

  Widget _buildList(ApiResult? result, InvoiceList? data, bool refreshing) {
    final options = <String, String>{
      '': _t('كل الحالات', 'All statuses'),
      'draft': _t('مسودة', 'Draft'),
      'issued': _t('تم الإصدار', 'Issued'),
      'partially_paid': _t('مدفوعة جزئيًا', 'Partially Paid'),
      'paid': _t('مدفوعة', 'Paid'),
      'cancelled': _t('ملغاة', 'Cancelled'),
      'void': _t('إبطال', 'Void'),
    };
    return FinancePanel(
      eyebrow: _t('الفلاتر', 'Filters'),
      title: _t('الفواتير', 'Invoices'),
      trailing: data == null
          ? null
          : FinanceCountChip(
              _t('الإجمالي ${data.total}', '${data.total} total'),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FinanceFormGrid(
            fields: [
              FinanceDropdown<String>(
                label: _t('الحالة', 'Status'),
                options: options,
                value: _filter,
                onSelected: (choice) {
                  if (choice == _filter) return;
                  setState(() => _filter = choice);
                  _refresh();
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (refreshing)
            Center(
              child: Text(_t('جارٍ تحميل الفواتير...', 'Loading invoices...')),
            )
          else if (result?.kind == ApiResultKind.offline ||
              result?.kind == ApiResultKind.failed)
            Center(child: Text(_errorText(result!)))
          else if (result?.kind == ApiResultKind.notFound ||
              data?.items.isEmpty == true)
            Padding(
              padding: const EdgeInsets.only(top: 46, bottom: 56),
              child: Column(
                children: [
                  FinanceEyebrow(_t('لا توجد نتائج', 'No results')),
                  const SizedBox(height: 23),
                  Text(
                    _t(
                      'لا توجد فواتير مطابقة لهذه الفلاتر',
                      'No invoices match these filters',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ],
              ),
            )
          else if (data == null)
            Center(
              child: Text(
                _t('تعذّر تحميل الفواتير', 'Could not load invoices'),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  for (final label in [
                    _t('الرقم', 'Number'),
                    _t('العميل', 'Client'),
                    _t('المشروع', 'Project'),
                    _t('الإجمالي', 'Total'),
                    _t('الحالة', 'Status'),
                  ])
                    DataColumn(label: Text(label)),
                ],
                rows: [
                  for (final row in data.items)
                    DataRow(
                      cells: [
                        DataCell(Text(row.number ?? _t('(مسودة)', '(Draft)'))),
                        DataCell(Text('${row.clientId}')),
                        DataCell(Text('${row.projectId}')),
                        DataCell(
                          Text(
                            '${row.total.displayTwoDecimals()} ${row.currency}',
                          ),
                        ),
                        DataCell(Text(row.displayStatus)),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _errorText(ApiResult result) => switch (result.kind) {
    ApiResultKind.offline => _t(
      'لا يوجد اتصال. لم تُرسل العملية.',
      'No connection. The request was not sent.',
    ),
    ApiResultKind.notFound => _t('السجل غير موجود.', 'Record not found.'),
    ApiResultKind.failed =>
      result.message ??
          _t('تعذّر إتمام العملية.', 'Could not complete the request.'),
    _ => '',
  };
}
