// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_dropdown.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import 'client_data.dart';
import 'client_strings.dart';
import 'client_widgets.dart';

/// One client's own page: `/clients/{id}` on the web.
///
/// The web's page (`web-erp/Features/Clients/Pages/ClientDetails.razor`) opens
/// with the client's name, its stage and the facts about it, then the profile
/// fields with an edit that saves, then the people it deals with, then the
/// lifecycle switches. That is what is here, in that order, against the same
/// endpoints: `GET /internal/clients/{id}`, `PATCH /internal/clients/{id}`,
/// `GET|POST /internal/clients/{id}/contacts`,
/// `PATCH /internal/clients/{id}/contacts/{contactId}`, and the four lifecycle
/// POSTs.
///
/// The web's services-and-projects section, its attention list and its activity
/// feed are not here. They are not the client's own fields - they are projects
/// and history, and they are another worker's area tonight. The last panel on
/// this page says so on the screen instead of leaving a blank that reads as a
/// client with no work.
class ClientPage extends StatefulWidget {
  const ClientPage({
    super.key,
    required this.api,
    required this.clientId,
    this.onBack,
    this.onUnauthorized,
  });

  final PageApi api;
  final int clientId;
  final VoidCallback? onBack;
  final VoidCallback? onUnauthorized;

  @override
  State<ClientPage> createState() => _ClientPageState();
}

class _ClientPageState extends State<ClientPage> {
  final _reader = FinanceReader<(ApiResult, ErpClient?)>();
  int _revision = 0;

  List<ClientContact> _contacts = const [];
  List<ClassificationTier> _tiers = const [];
  bool _contactsLoading = true;

  bool _editing = false;
  bool _saving = false;
  String? _message;
  final _clientType = TextEditingController();
  final _specs = TextEditingController();
  final _brief = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  String _stage = 'Prospect';

  final _newContact = TextEditingController();
  bool _contactBusy = false;

  bool _lifecycleBusy = false;
  String? _lifecycleMessage;
  bool _confirmArchive = false;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _s(String ar, String en) => _arabic ? ar : en;
  String _t(Word w) => _arabic ? w.ar : w.en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ClientPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.api, oldWidget.api) &&
        widget.clientId == oldWidget.clientId) {
      return;
    }
    _reader.clear();
    _contacts = const [];
    _contactsLoading = true;
    _editing = false;
    _message = null;
    _load();
  }

  @override
  void dispose() {
    _reader.dispose();
    for (final controller in [
      _clientType,
      _specs,
      _brief,
      _phone,
      _email,
      _address,
      _notes,
      _newContact,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final api = widget.api;
    final id = widget.clientId;
    final revision = ++_revision;
    await _reader.load(() async {
      final result = await api.get('/internal/clients/$id');
      final client = result.kind == ApiResultKind.ok && result.json is Map
          ? ErpClient.fromJson(result.map!)
          : null;
      return (result, client);
    });
    if (!mounted || revision != _revision || !identical(widget.api, api)) {
      return;
    }
    if (_reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
      return;
    }
    setState(() => _contactsLoading = true);
    final contacts = await api.get('/internal/clients/$id/contacts');
    final tiers = await api.get('/internal/clients/classification-tiers');
    if (!mounted || revision != _revision) return;
    setState(() {
      _contacts = contacts.kind == ApiResultKind.ok
          ? ClientContact.listFromJson(contacts.json)
          : const [];
      if (tiers.kind == ApiResultKind.ok) {
        _tiers = ClassificationTier.listFromJson(tiers.json);
      }
      _contactsLoading = false;
    });
  }

  void _startEditing(ErpClient client) {
    _stage = client.stage.isEmpty ? 'Prospect' : client.stage;
    _clientType.text = client.clientType ?? '';
    _specs.text = client.projectSpecs ?? '';
    _brief.text = client.shortBrief ?? '';
    _phone.text = client.phone ?? '';
    _email.text = client.email ?? '';
    _address.text = client.address ?? '';
    _notes.text = client.notes ?? '';
    setState(() {
      _editing = true;
      _message = null;
    });
  }

  Future<void> _save(ErpClient client) async {
    if (_saving) return;
    final api = widget.api;
    setState(() {
      _saving = true;
      _message = null;
    });
    final result = await api.patch(
      '/internal/clients/${client.id}',
      body: {
        'name': client.name,
        'onboarding_status': _stage,
        'client_type': _emptyToNull(_clientType.text),
        'project_specs': _emptyToNull(_specs.text),
        'short_brief': _emptyToNull(_brief.text),
        'phone': _emptyToNull(_phone.text),
        'address': _emptyToNull(_address.text),
        'email': _emptyToNull(_email.text),
        'notes': _emptyToNull(_notes.text),
        'account_manager_user_id': client.accountManagerUserId,
      },
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _saving = false;
      if (result.kind == ApiResultKind.ok) {
        _editing = false;
        _message = _t(Cl.clientSaved);
      } else {
        _message = _errorText(result);
      }
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _addContact() async {
    final name = _newContact.text.trim();
    if (name.isEmpty || _contactBusy) return;
    final api = widget.api;
    setState(() {
      _contactBusy = true;
      _message = null;
    });
    final result = await api.post(
      '/internal/clients/${widget.clientId}/contacts',
      body: {'name': name, 'is_primary': _contacts.isEmpty},
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _contactBusy = false;
      if (result.kind == ApiResultKind.ok) {
        _newContact.clear();
      } else {
        _message = _errorText(result);
      }
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _updateContact(
    ClientContact contact, {
    bool? primary,
    bool? active,
  }) async {
    if (_contactBusy) return;
    final api = widget.api;
    setState(() {
      _contactBusy = true;
      _message = null;
    });
    final result = await api.patch(
      '/internal/clients/${widget.clientId}/contacts/${contact.id}',
      body: {
        'name': contact.name,
        if (primary != null) 'is_primary': primary,
        if (active != null) 'is_active': active,
      },
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _contactBusy = false;
      if (result.kind != ApiResultKind.ok) _message = _errorText(result);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _lifecycle(String action) async {
    if (_lifecycleBusy) return;
    final api = widget.api;
    setState(() {
      _lifecycleBusy = true;
      _lifecycleMessage = null;
    });
    final result = await api.post(
      '/internal/clients/${widget.clientId}/$action',
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _lifecycleBusy = false;
      _confirmArchive = false;
      _lifecycleMessage = result.kind == ApiResultKind.ok
          ? _lifecycleDone(action)
          : _errorText(result);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  String _lifecycleDone(String action) => switch (action) {
    'suspend' => _s('تم تعليق العميل.', 'Client suspended.'),
    'reactivate' => _s('تمت إعادة تفعيل العميل.', 'Client reactivated.'),
    'archive' => _s('تم حذف العميل مؤقتًا (أُرشف).', 'Client archived.'),
    'restore' => _s('تمت استعادة العميل.', 'Client restored.'),
    _ => _s('تم.', 'Done.'),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final result = _reader.value?.$1;
      if (result?.kind == ApiResultKind.locked ||
          result?.kind == ApiResultKind.unauthorized) {
        return const SizedBox.shrink();
      }
      final client = _reader.value?.$2;
      if (client == null) {
        final loading = _reader.status == FinanceReadStatus.loading;
        return Padding(
          padding: const EdgeInsets.all(38),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.onBack != null) _backButton(),
              const SizedBox(height: 24),
              if (loading)
                Text(
                  _t(Cl.loadingClient),
                  style: const TextStyle(fontSize: 14, color: DesktopTokens.meta),
                )
              else
                FinanceEmptyState(
                  eyebrow: _s('غير موجود', 'Not found'),
                  title: _s(
                    'العميل مش متاح',
                    'This client is not available',
                  ),
                  description: _s(
                    'العميل ده مش محفوظ على الجهاز أو مش ظاهر للحساب اللي داخل بيه.',
                    "This client is not cached on this device, or it is not visible to the current session.",
                  ),
                ),
            ],
          ),
        );
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(38, 40, 38, 56),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(client),
            const SizedBox(height: DesktopTokens.space24),
            if (_message != null) ...[
              Text(
                _message!,
                style: const TextStyle(fontSize: 13, color: DesktopTokens.accent),
              ),
              const SizedBox(height: DesktopTokens.space16),
            ],
            _profilePanel(client),
            const SizedBox(height: DesktopTokens.space24),
            _contactsPanel(),
            const SizedBox(height: DesktopTokens.space24),
            _lifecyclePanel(client),
            const SizedBox(height: DesktopTokens.space24),
            _gapsPanel(),
          ],
        ),
      );
    },
  );

  Widget _backButton() => FinanceButton(
    label: _t(Cl.backToClients),
    onPressed: widget.onBack,
  );

  Widget _header(ErpClient client) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _backButton(),
            const SizedBox(width: DesktopTokens.space16),
            FinanceEyebrow(_t(Cl.client)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClientAvatar(name: client.name, size: 44),
            const SizedBox(width: DesktopTokens.space16),
            Expanded(
              child: Text(
                client.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: (theme.textTheme.headlineSmall ?? const TextStyle())
                    .copyWith(
                      fontSize: 24,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: DesktopTokens.ink,
                    ),
              ),
            ),
            const SizedBox(width: DesktopTokens.space16),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ClientChip(clientStageLabel(client.stage, _arabic)),
                if (client.isSuspended)
                  ClientChip(_t(Cl.suspended), tone: ClientChipTone.warning),
                if (client.isArchived)
                  ClientChip(_t(Cl.archivedSoft), tone: ClientChipTone.danger),
              ],
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space20),
        Container(
          padding: const EdgeInsets.symmetric(vertical: DesktopTokens.space16),
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: DesktopTokens.hairline),
              bottom: BorderSide(color: DesktopTokens.hairline),
            ),
          ),
          child: Wrap(
            spacing: DesktopTokens.space40,
            runSpacing: DesktopTokens.space16,
            children: [
              ClientFact(
                label: _t(Cl.classification),
                value: _tierName(client.tierId),
              ),
              ClientFact(
                label: _t(Cl.clientSince),
                value: clientDate(client.sinceIso, _arabic).isEmpty
                    ? '—'
                    : clientDate(client.sinceIso, _arabic),
              ),
              ClientFact(
                label: _t(Cl.phone),
                value: client.phone ?? '—',
                ltr: true,
              ),
              ClientFact(
                label: _t(Cl.email),
                value: client.email ?? '—',
                ltr: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _profilePanel(ErpClient client) => FinancePanel(
    eyebrow: _t(Cl.profile),
    title: _t(Cl.clientInformation),
    trailing: FinanceButton(
      label: _editing ? _t(Cl.cancel) : _t(Cl.edit),
      onPressed: _editing
          ? () => setState(() => _editing = false)
          : () => _startEditing(client),
    ),
    child: _editing
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FinanceFormGrid(
                fields: [
                  FinanceDropdown<String>(
                    label: _t(Cl.stage),
                    options: {
                      'Prospect': _t(Cl.stageProspect),
                      'Onboarding': _t(Cl.stageOnboarding),
                      'Active': _t(Cl.stageActive),
                    },
                    value: _stage,
                    onSelected: (value) => setState(() => _stage = value),
                  ),
                  ClientTextField(
                    label: _t(Cl.clientType),
                    controller: _clientType,
                    hint: _t(Cl.clientTypeHint),
                  ),
                ],
              ),
              const SizedBox(height: DesktopTokens.space20),
              ClientTextField(
                label: _t(Cl.projectSpecs),
                controller: _specs,
                lines: 2,
              ),
              const SizedBox(height: DesktopTokens.space20),
              ClientTextField(
                label: _t(Cl.shortBrief),
                controller: _brief,
                lines: 2,
              ),
              const SizedBox(height: DesktopTokens.space20),
              FinanceFormGrid(
                fields: [
                  ClientTextField(
                    label: _t(Cl.phone),
                    controller: _phone,
                    ltr: true,
                  ),
                  ClientTextField(
                    label: _t(Cl.email),
                    controller: _email,
                    ltr: true,
                  ),
                ],
              ),
              const SizedBox(height: DesktopTokens.space20),
              ClientTextField(label: _t(Cl.address), controller: _address),
              const SizedBox(height: DesktopTokens.space20),
              ClientTextField(label: _t(Cl.notes), controller: _notes, lines: 2),
              const SizedBox(height: DesktopTokens.space24),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FinanceButton(
                  label: _saving ? _t(Cl.saving) : _t(Cl.save),
                  onPressed: _saving ? null : () => _save(client),
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _factLine(_t(Cl.clientTypeColon), client.clientType),
              _factLine(_t(Cl.projectSpecsColon), client.projectSpecs),
              _factLine(_t(Cl.shortBriefColon), client.shortBrief),
              _factLine(_t(Cl.addressColon), client.address),
              _factLine(_t(Cl.notesColon), client.notes),
            ],
          ),
  );

  Widget _factLine(String label, String? value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: DesktopTokens.space12),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
                fontSize: 13.5,
                height: 1.6,
                fontWeight: FontWeight.w700,
                color: DesktopTokens.secondary,
              ),
            ),
            TextSpan(
              text: (value == null || value.isEmpty) ? '—' : value,
              style: (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
                fontSize: 13.5,
                height: 1.6,
                color: DesktopTokens.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contactsPanel() => FinancePanel(
    eyebrow: _t(Cl.relationship),
    title: _t(Cl.contacts),
    trailing: _contactsLoading
        ? null
        : FinanceCountChip('${_contacts.length}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_contactsLoading)
          Text(
            _t(Cl.loading),
            style: const TextStyle(fontSize: 13, color: DesktopTokens.meta),
          )
        else if (_contacts.isEmpty)
          Text(
            _t(Cl.noContacts),
            style: const TextStyle(fontSize: 13, color: DesktopTokens.meta),
          )
        else
          for (final contact in _contacts)
            Padding(
              padding: const EdgeInsets.only(bottom: DesktopTokens.space12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      contact.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: DesktopTokens.ink,
                      ),
                    ),
                  ),
                  if (contact.isPrimary) ...[
                    ClientChip(_t(Cl.primary)),
                    const SizedBox(width: 8),
                  ],
                  ClientChip(
                    contact.isActive ? _t(Cl.active) : _t(Cl.inactive),
                    tone: contact.isActive
                        ? ClientChipTone.quiet
                        : ClientChipTone.warning,
                  ),
                  const SizedBox(width: DesktopTokens.space12),
                  ClientSmallButton(
                    label: contact.isPrimary
                        ? _t(Cl.unmarkPrimary)
                        : _t(Cl.markPrimary),
                    onPressed: _contactBusy
                        ? null
                        : () => _updateContact(
                            contact,
                            primary: !contact.isPrimary,
                          ),
                  ),
                  const SizedBox(width: 8),
                  ClientSmallButton(
                    label: contact.isActive ? _t(Cl.deactivate) : _t(Cl.reactivate),
                    onPressed: _contactBusy
                        ? null
                        : () => _updateContact(
                            contact,
                            active: !contact.isActive,
                          ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: DesktopTokens.space16),
        FinanceFormGrid(
          fields: [
            ClientTextField(
              label: _t(Cl.contactName),
              controller: _newContact,
              hint: _t(Cl.contactNameHint),
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FinanceButton(
            label: _t(Cl.addContact),
            onPressed: _contactBusy ? null : _addContact,
          ),
        ),
      ],
    ),
  );

  Widget _lifecyclePanel(ErpClient client) => FinancePanel(
    eyebrow: _t(Cl.lifecycle),
    title: _t(Cl.clientStatus),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (client.isArchived) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ClientChip(_t(Cl.archivedSoft), tone: ClientChipTone.danger),
          ),
          const SizedBox(height: DesktopTokens.space16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FinanceButton(
              label: _t(Cl.restore),
              onPressed: _lifecycleBusy ? null : () => _lifecycle('restore'),
            ),
          ),
        ] else ...[
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            children: [
              FinanceButton(
                label: client.isSuspended ? _t(Cl.reactivate) : _t(Cl.suspend),
                onPressed: _lifecycleBusy
                    ? null
                    : () => _lifecycle(
                        client.isSuspended ? 'reactivate' : 'suspend',
                      ),
              ),
              if (_confirmArchive) ...[
                FinanceButton(
                  label: _t(Cl.archiveYes),
                  onPressed: _lifecycleBusy
                      ? null
                      : () => _lifecycle('archive'),
                ),
                FinanceButton(
                  label: _t(Cl.cancel),
                  onPressed: () => setState(() => _confirmArchive = false),
                ),
              ] else
                FinanceButton(
                  label: _t(Cl.softDelete),
                  onPressed: _lifecycleBusy
                      ? null
                      : () => setState(() => _confirmArchive = true),
                ),
            ],
          ),
        ],
        if (_lifecycleMessage != null) ...[
          const SizedBox(height: DesktopTokens.space12),
          Text(
            _lifecycleMessage!,
            style: const TextStyle(fontSize: 13, color: DesktopTokens.accent),
          ),
        ],
      ],
    ),
  );

  Widget _gapsPanel() => FinancePanel(
    eyebrow: _s('الحدود', 'Scope'),
    title: _t(Cl.gapsTitle),
    child: Text(
      _t(Cl.gapsBody),
      style: const TextStyle(
        fontSize: 13,
        height: 1.7,
        color: DesktopTokens.meta,
      ),
    ),
  );

  String _tierName(int? tierId) {
    if (tierId == null) return _t(Cl.notClassified);
    for (final tier in _tiers) {
      if (tier.id == tierId) return tier.name;
    }
    return _s('مستوى #$tierId', 'Tier #$tierId');
  }

  String _errorText(ApiResult result) => switch (result.kind) {
    ApiResultKind.offline => _s(
      'لا يوجد اتصال. لم تُرسل العملية.',
      'No connection. The request was not sent.',
    ),
    ApiResultKind.notFound => _s('السجل غير موجود.', 'Record not found.'),
    ApiResultKind.failed =>
      result.status == 403
          ? _s(
              'مش مسموح لك بالإجراء ده.',
              'Your account is not allowed to do that.',
            )
          : _s('تعذّر إتمام العملية.', 'Could not complete the request.'),
    _ => '',
  };
}

String? _emptyToNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
