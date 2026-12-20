/// إعدادات التواصل, the web's `/control-panel/communication` page.
///
/// Two surfaces, in the web's order: the meeting providers a room can open on
/// (with the one button per row that switches it), then the company-wide
/// communication policy every narrower scope falls back to. The words are the
/// web's, copied from the live page; the Arabic is exactly what it prints.
///
/// Both writes go to the same endpoints the web uses: PATCH on one provider's
/// `is_enabled`, and POST of a company-scoped policy. A refused write is said
/// out loud in the page instead of the control pretending it took.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'control_panel_kit.dart';

class ControlPanelCommunicationPage extends StatefulWidget {
  const ControlPanelCommunicationPage({super.key, required this.api});

  final PageApi api;

  @override
  State<ControlPanelCommunicationPage> createState() => _ControlPanelCommunicationPageState();
}

class _ControlPanelCommunicationPageState extends State<ControlPanelCommunicationPage> {
  List<_Provider> _providers = const [];
  _PolicyDraft _draft = const _PolicyDraft();
  bool _loading = true;
  bool _busy = false;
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
    final answers = await Future.wait([
      widget.api.get('/communications/providers'),
      widget.api.get('/communications/policies', query: const {'scope_type': 'company'}),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      final providers = answers[0];
      if (providers.kind == ApiResultKind.ok) {
        _providers = [
          for (final row in cpRows(providers.json)) _Provider.fromJson(row),
        ];
        _note = null;
      } else {
        _note = _failure(providers);
      }
      final policies = answers[1];
      if (policies.kind == ApiResultKind.ok) {
        _draft = _PolicyDraft.fromRows(cpRows(policies.json));
        _retentionController.text = _draft.retentionDays;
      }
    });
  }

  String _failure(ApiResult result) => switch (result.kind) {
    ApiResultKind.offline => _t(
      'مفيش اتصال. الصفحة دي بتقرا من السيرفر.',
      'No connection. This page reads from the server.',
    ),
    ApiResultKind.locked => _t('الجلسة مقفولة.', 'The session is locked.'),
    _ => _t('مقدرناش نقرا من السيرفر. جرّب تحديث.', 'Could not read from the server. Try Refresh.'),
  };

  Future<void> _toggleProvider(_Provider provider) async {
    setState(() => _busy = true);
    final result = await widget.api.patch(
      '/communications/providers/${provider.id}',
      body: {'is_enabled': !provider.enabled},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _createPolicy() async {
    setState(() => _busy = true);
    final result = await widget.api.post('/communications/policies', body: {
      'scope_type': 'company',
      'communication_enabled': _draft.communicationEnabled,
      'employee_communication_enabled': _draft.employeeEnabled,
      'client_communication_enabled': _draft.clientEnabled,
      'text_enabled': _draft.text,
      'attachments_enabled': _draft.attachments,
      'voice_enabled': _draft.voice,
      'video_enabled': _draft.video,
      'screen_sharing_enabled': _draft.screenSharing,
      'recording_enabled': _draft.recording,
      'mandatory_recording': _draft.mandatoryRecording,
      'external_providers_allowed': _draft.externalProvidersAllowed,
      'legal_hold': _draft.legalHold,
      'archive_access_policy': _draft.archiveAccess,
      'administrative_deletion_policy': _draft.deletion,
      'retention_days': int.tryParse(_draft.retentionDays) ?? 0,
      'allowed_providers': _draft.allowedProviders,
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return CpPage(
      eyebrow: _t('لوحة التحكم', 'Control Panel'),
      title: _t('إعدادات التواصل', 'Communication settings'),
      subtitle: _t(
        'مزودو الاجتماعات المتاحون، وسياسة مركز التواصل على مستوى الشركة (محادثة الموظفين، المحادثة الجماعية، '
            'محادثة العميل، المحادثة الجماعية للعميل، غرفة الاجتماعات) التي تلجأ إليها كل سياسة أضيق نطاقًا '
            '(قسم/عميل/مشروع/غرفة) عندما لا تحدد قيمة بنفسها. المسؤول التقني وحده يمكنه تغيير أي من هذين — '
            'وبقية المستخدمين يرون الحالة الحالية فقط.',
        'The meeting providers that are available, and the company-wide Communication Center policy '
            '(Employee Chat, Group Chat, Client Chat, Client Group Chat, Meeting Room) that every narrower '
            'department/client/project/room policy falls back to when it does not itself set a value. '
            'Only a technical administrator may change either of these — everyone else sees the current state.',
      ),
      actions: [
        CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load),
      ],
      children: [
        if (_note != null) CpNote(_note!),
        _providersCard(),
        _policyCard(),
      ],
    );
  }

  Widget _providersCard() {
    return CpCard(
      eyebrow: _t('غرفة الاجتماعات', 'Meeting room'),
      title: _t('المزوّدون', 'Providers'),
      note: _t(
        'مزودو الاجتماعات الذين يمكن للمستخدم الاختيار من بينهم عند بدء جلسة غرفة اجتماعات أو غرفة اجتماعات عميل. '
            'تتطلب إضافة مزود جديد لاحقًا فقط بيانات اعتماد الخادم بالإضافة إلى صف هنا — دون الحاجة لإعادة بناء '
            'الواجهة الأمامية.',
        'The meeting providers a user may pick from when starting a Meeting Room or Client Meeting Room session. '
            'Adding a new provider later only requires backend credentials plus a row here — no frontend rebuild.',
      ),
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
          )
        else if (_providers.isEmpty)
          CpEmptyState(
            eyebrow: _t('مفيش مزودين', 'No providers'),
            title: _t('مفيش مزودي اجتماعات مفعّلين', 'No meeting providers are enabled'),
            description: _t(
              'المسؤول يقدر يفعّل واحد من لوحة التحكم.',
              'An administrator can enable one in Control Panel.',
            ),
          )
        else
          CpTable(
            columns: [
              CpColumn(_t('المزوّد', 'Provider'), flex: 3),
              CpColumn(_t('النوع', 'Type'), flex: 3),
              CpColumn(_t('الحالة', 'Status'), flex: 2),
              const CpColumn('', flex: 2),
            ],
            rows: [
              for (final provider in _providers)
                [
                  CpCell(provider.name, strong: true),
                  CpCell(
                    provider.native
                        ? _t('أصلي (بدون بيانات اعتماد خارجية)', 'Native (no external credentials)')
                        : _t('خارجي', 'External'),
                    muted: true,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: CpTag(
                      provider.enabled ? _t('مفعَّل', 'Enabled') : _t('معطَّل', 'Disabled'),
                      tone: provider.enabled ? CpTone.success : CpTone.danger,
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: CpButton(
                      provider.enabled ? _t('تعطيل', 'Disable') : _t('تفعيل', 'Enable'),
                      compact: true,
                      onPressed: _busy ? null : () => _toggleProvider(provider),
                    ),
                  ),
                ],
            ],
          ),
      ],
    );
  }

  Widget _policyCard() {
    final draft = _draft;
    return CpCard(
      eyebrow: _t('على مستوى الشركة', 'Company-wide'),
      title: _t('سياسة التواصل', 'Communication policy'),
      note: draft.exists
          ? _t(
              'السياسة دي هي اللي كل نطاق أضيق بيرجع لها لما مبيحددش قيمة بنفسه.',
              'This policy is what every narrower scope falls back to when it does not set a value itself.',
            )
          : _t(
              'لم يتم إنشاء سياسة على مستوى الشركة بعد. كل نطاق أضيق (قسم، عميل، مشروع، غرفة) لا يزال يُحل عبر '
                  'الإعدادات الافتراضية الحالية إلى أن يتم إنشاء واحدة هنا.',
              'No company-wide policy has been created yet. Every narrower scope (department, client, project, '
                  'room) still resolves via existing defaults until one is created here.',
            ),
      children: [
        CpCheck(
          label: _t('التواصل مفعّل على مستوى الشركة', 'Communication enabled company-wide'),
          value: draft.communicationEnabled,
          onChanged: (next) => setState(() => _draft = draft.copyWith(communicationEnabled: next)),
        ),
        CpCheck(
          label: _t('التواصل بين الموظفين (داخلي)', 'Employee-to-employee communication (internal)'),
          value: draft.employeeEnabled,
          onChanged: (next) => setState(() => _draft = draft.copyWith(employeeEnabled: next)),
        ),
        CpCheck(
          label: _t('التواصل بين الموظف والعميل (عملاء)', 'Employee-to-client communication (Client)'),
          value: draft.clientEnabled,
          onChanged: (next) => setState(() => _draft = draft.copyWith(clientEnabled: next)),
        ),
        CpCheck(
          label: _t('الرسائل النصية', 'Text messages'),
          value: draft.text,
          onChanged: (next) => setState(() => _draft = draft.copyWith(text: next)),
        ),
        CpCheck(
          label: _t('المرفقات', 'Attachments'),
          value: draft.attachments,
          onChanged: (next) => setState(() => _draft = draft.copyWith(attachments: next)),
        ),
        CpCheck(
          label: _t('صوت', 'Voice'),
          value: draft.voice,
          onChanged: (next) => setState(() => _draft = draft.copyWith(voice: next)),
        ),
        CpCheck(
          label: _t('فيديو', 'Video'),
          value: draft.video,
          onChanged: (next) => setState(() => _draft = draft.copyWith(video: next)),
        ),
        CpCheck(
          label: _t('مشاركة الشاشة', 'Screen sharing'),
          value: draft.screenSharing,
          onChanged: (next) => setState(() => _draft = draft.copyWith(screenSharing: next)),
        ),
        CpCheck(
          label: _t('جارٍ التسجيل', 'Recording in progress'),
          value: draft.recording,
          onChanged: (next) => setState(() => _draft = draft.copyWith(recording: next)),
        ),
        CpCheck(
          label: _t('التسجيل إلزامي عند تفعيله', 'Recording is mandatory when enabled'),
          value: draft.mandatoryRecording,
          onChanged: (next) => setState(() => _draft = draft.copyWith(mandatoryRecording: next)),
        ),
        CpCheck(
          label: _t(
            'السماح بمزودين خارجيين (غير G-Empire الأصلي)',
            'External providers allowed (beyond G-Empire Native)',
          ),
          value: draft.externalProvidersAllowed,
          onChanged: (next) => setState(() => _draft = draft.copyWith(externalProvidersAllowed: next)),
        ),
        CpCheck(
          label: _t(
            'حجز قانوني (يمنع الحذف النهائي مهما كان الدور)',
            'Legal hold (blocks permanent deletion regardless of role)',
          ),
          value: draft.legalHold,
          onChanged: (next) => setState(() => _draft = draft.copyWith(legalHold: next)),
        ),
        CpFormRow(
          children: [
            CpField(
              label: _t('الوصول إلى الأرشيف', 'Archive access'),
              child: CpSelect(
                value: draft.archiveAccess,
                items: [
                  (value: 'participants', label: _t('المشاركون فقط', 'Participants only')),
                  (value: 'organization', label: _t('المؤسسة بأكملها', 'The whole organization')),
                  (value: 'administrators', label: _t('المسؤولون فقط', 'Administrators only')),
                  (value: 'none', label: _t('لا أحد (مقفل بالكامل)', 'Nobody (fully locked)')),
                ],
                onChanged: (next) => setState(
                  () => _draft = draft.copyWith(archiveAccess: next ?? draft.archiveAccess),
                ),
              ),
            ),
            CpField(
              label: _t('الحذف النهائي', 'Permanent deletion'),
              child: CpSelect(
                value: draft.deletion,
                items: [
                  (
                    value: 'administrators_only',
                    label: _t(
                      'المسؤولون فقط (مستوى المالك، مُطبَّق من جانب الخادم)',
                      'Administrators only (Owner-tier, enforced server-side)',
                    ),
                  ),
                  (value: 'allowed', label: _t('مسموح به', 'Allowed')),
                  (value: 'disabled', label: _t('معطَّل بالكامل', 'Fully disabled')),
                ],
                onChanged: (next) => setState(
                  () => _draft = draft.copyWith(deletion: next ?? draft.deletion),
                ),
              ),
            ),
            CpField(
              label: _t('Retention (days, 0 = indefinite)', 'Retention (days, 0 = indefinite)'),
              child: CpInput(
                controller: _retentionController,
                numeric: true,
                onChanged: (next) => _draft = _draft.copyWith(retentionDays: next),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('خارجي', 'External'),
                    style: const TextStyle(
                      color: DesktopTokens.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontVariations: [FontVariation.weight(700)],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _t(
                      'مزودو الخدمة المسموح بهم عند السماح بالخارجي',
                      'Allowed providers when external is permitted',
                    ),
                    style: const TextStyle(
                      color: DesktopTokens.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontVariations: [FontVariation.weight(700)],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 18,
          runSpacing: 4,
          children: [
            for (final provider in _providers)
              CpCheck(
                label: provider.name,
                value: draft.allowedProviders.contains(provider.code),
                onChanged: (next) {
                  final codes = {...draft.allowedProviders};
                  if (next) {
                    codes.add(provider.code);
                  } else {
                    codes.remove(provider.code);
                  }
                  setState(() => _draft = draft.copyWith(allowedProviders: codes));
                },
              ),
          ],
        ),
        Row(
          children: [
            CpButton(
              _t('إنشاء سياسة على مستوى الشركة', 'Create company-wide policy'),
              onPressed: _busy ? null : _createPolicy,
            ),
          ],
        ),
      ],
    );
  }

  final TextEditingController _retentionController = TextEditingController(text: '0');

  @override
  void dispose() {
    _retentionController.dispose();
    super.dispose();
  }
}

class _Provider {
  const _Provider({
    required this.id,
    required this.code,
    required this.name,
    required this.native,
    required this.enabled,
  });

  final int id;
  final String code;
  final String name;
  final bool native;
  final bool enabled;

  factory _Provider.fromJson(Map<String, dynamic> row) => _Provider(
    id: cpInt(cpField(row, const ['id', 'provider_id'])),
    code: cpStr(cpField(row, const ['code', 'provider_code', 'providerCode'])),
    name: cpStr(cpField(row, const ['name', 'provider_name', 'providerName']), '—'),
    native: cpBool(cpField(row, const ['is_native', 'isNative', 'native'])),
    enabled: cpBool(cpField(row, const ['is_enabled', 'isEnabled', 'enabled'])),
  );
}

/// The company-scoped policy as the page edits it: the web's own field names,
/// with the defaults the live page shows before one exists.
class _PolicyDraft {
  const _PolicyDraft({
    this.exists = false,
    this.communicationEnabled = false,
    this.employeeEnabled = false,
    this.clientEnabled = false,
    this.text = false,
    this.attachments = false,
    this.voice = false,
    this.video = false,
    this.screenSharing = false,
    this.recording = false,
    this.mandatoryRecording = false,
    this.externalProvidersAllowed = false,
    this.legalHold = false,
    this.archiveAccess = 'participants',
    this.deletion = 'administrators_only',
    this.retentionDays = '0',
    this.allowedProviders = const {},
  });

  final bool exists;
  final bool communicationEnabled,
      employeeEnabled,
      clientEnabled,
      text,
      attachments,
      voice,
      video,
      screenSharing,
      recording,
      mandatoryRecording,
      externalProvidersAllowed,
      legalHold;
  final String archiveAccess;
  final String deletion;
  final String retentionDays;
  final Set<String> allowedProviders;

  factory _PolicyDraft.fromRows(List<Map<String, dynamic>> rows) {
    Map<String, dynamic>? row;
    for (final candidate in rows) {
      final scope = cpStr(cpField(candidate, const ['scope_type', 'scopeType', 'scope']));
      if (scope.isEmpty || scope == 'company') {
        row = candidate;
        break;
      }
    }
    if (row == null) return const _PolicyDraft();
    final policy = row;
    bool flag(List<String> keys, [bool fallback = false]) =>
        cpBool(cpField(policy, keys), fallback);
    return _PolicyDraft(
      exists: true,
      communicationEnabled: flag(const ['communication_enabled', 'communicationEnabled']),
      employeeEnabled: flag(const ['employee_communication_enabled', 'employeeCommunicationEnabled']),
      clientEnabled: flag(const ['client_communication_enabled', 'clientCommunicationEnabled']),
      text: flag(const ['text_enabled', 'textEnabled']),
      attachments: flag(const ['attachments_enabled', 'attachmentsEnabled']),
      voice: flag(const ['voice_enabled', 'voiceEnabled']),
      video: flag(const ['video_enabled', 'videoEnabled']),
      screenSharing: flag(const ['screen_sharing_enabled', 'screenSharingEnabled']),
      recording: flag(const ['recording_enabled', 'recordingEnabled']),
      mandatoryRecording: flag(const ['mandatory_recording', 'mandatoryRecording']),
      externalProvidersAllowed: flag(const ['external_providers_allowed', 'externalProvidersAllowed']),
      legalHold: flag(const ['legal_hold', 'legalHold']),
      archiveAccess: cpStr(
        cpField(policy, const ['archive_access_policy', 'archiveAccessPolicy']),
        'participants',
      ),
      deletion: cpStr(
        cpField(policy, const ['administrative_deletion_policy', 'administrativeDeletionPolicy']),
        'administrators_only',
      ),
      retentionDays: cpStr(cpField(policy, const ['retention_days', 'retentionDays']), '0'),
      allowedProviders: {
        for (final code in (cpField(policy, const ['allowed_providers', 'allowedProviders']) as List? ?? const []))
          cpStr(code),
      },
    );
  }

  _PolicyDraft copyWith({
    bool? communicationEnabled,
    bool? employeeEnabled,
    bool? clientEnabled,
    bool? text,
    bool? attachments,
    bool? voice,
    bool? video,
    bool? screenSharing,
    bool? recording,
    bool? mandatoryRecording,
    bool? externalProvidersAllowed,
    bool? legalHold,
    String? archiveAccess,
    String? deletion,
    String? retentionDays,
    Set<String>? allowedProviders,
  }) => _PolicyDraft(
    exists: exists,
    communicationEnabled: communicationEnabled ?? this.communicationEnabled,
    employeeEnabled: employeeEnabled ?? this.employeeEnabled,
    clientEnabled: clientEnabled ?? this.clientEnabled,
    text: text ?? this.text,
    attachments: attachments ?? this.attachments,
    voice: voice ?? this.voice,
    video: video ?? this.video,
    screenSharing: screenSharing ?? this.screenSharing,
    recording: recording ?? this.recording,
    mandatoryRecording: mandatoryRecording ?? this.mandatoryRecording,
    externalProvidersAllowed: externalProvidersAllowed ?? this.externalProvidersAllowed,
    legalHold: legalHold ?? this.legalHold,
    archiveAccess: archiveAccess ?? this.archiveAccess,
    deletion: deletion ?? this.deletion,
    retentionDays: retentionDays ?? this.retentionDays,
    allowedProviders: allowedProviders ?? this.allowedProviders,
  );
}
