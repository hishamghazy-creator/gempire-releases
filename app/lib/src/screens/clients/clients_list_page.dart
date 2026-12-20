// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../finance/finance_dropdown.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';
import 'client_data.dart';
import 'client_strings.dart';
import 'client_widgets.dart';

/// The clients list: `/clients` on the web.
///
/// The web's own page (`web-erp/Features/Clients/Pages/ClientsList.razor`) is
/// the reference, and this screen carries the same things in the same order:
/// a heading with refresh and add, the add form behind a button, a search box
/// and a status filter, then the clients as cards that open each client's own
/// page. It reads the same endpoint the web reads (`GET /internal/clients`) and
/// posts the same body to create one, so the same record says the same thing on
/// both sides.
///
/// Permanent delete is implemented here - a DELETE on the client's own route,
/// behind a confirm, exactly as the web's bin button does it - and so is
/// archive. One thing the web's page has and this one does not, said out loud
/// rather than drawn as if it worked: the compact table and the stage-lanes
/// views, which the web shows only when a person's own display profile asks for
/// them; the default profile shows the gallery built here.
class ClientsListPage extends StatefulWidget {
  const ClientsListPage({
    super.key,
    required this.api,
    this.onOpen,
    this.onUnauthorized,
    this.lastSync,
  });

  final PageApi api;

  /// When this PC last finished a sync. The shell keeps it; the page prints it
  /// under the description the way the web prints its freshness line.
  final DateTime? lastSync;

  /// Opens a client's own page. The shell owns routes, so it is told the id.
  final void Function(int clientId)? onOpen;
  final VoidCallback? onUnauthorized;

  @override
  State<ClientsListPage> createState() => _ClientsListPageState();
}

class _ClientsListPageState extends State<ClientsListPage> {
  final _reader = FinanceReader<(ApiResult, ClientList?)>();
  final _search = TextEditingController();

  List<ClassificationTier> _tiers = const [];
  List<String> _serviceLines = const [];
  bool _servicesFailed = false;

  String _status = '';
  int _revision = 0;

  // Add form.
  bool _showAdd = false;
  bool _creating = false;
  String? _message;
  final _name = TextEditingController();
  final _clientType = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _specs = TextEditingController();
  final _brief = TextEditingController();
  final _notes = TextEditingController();
  final _services = <String>{};
  int? _newTier;
  String _newStage = 'Prospect';

  // Row actions.
  int? _busyClientId;
  int? _confirmArchiveId;
  int? _confirmDeleteId;
  String? _rowMessage;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _s(String ar, String en) => _arabic ? ar : en;
  String _t(Word w) => _arabic ? w.ar : w.en;

  @override
  void initState() {
    super.initState();
    // Typing narrows the list as it is typed, like the web's own search box;
    // the filter is applied on every rebuild, so the box asks for one.
    _search.addListener(_onSearchChanged);
    _refresh();
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ClientsListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.api, oldWidget.api)) return;
    _reader.clear();
    _status = '';
    _search.text = '';
    _refresh();
  }

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    _reader.dispose();
    for (final controller in [
      _search,
      _name,
      _clientType,
      _phone,
      _email,
      _address,
      _specs,
      _brief,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    final api = widget.api;
    final status = _status;
    final revision = ++_revision;
    await _reader.load(() async {
      final result = await api.get(
        '/internal/clients',
        query: {if (status.isNotEmpty) 'status': status},
      );
      return (
        result,
        result.kind == ApiResultKind.ok ? ClientList.fromJson(result.json) : null,
      );
    });
    if (!mounted || !identical(widget.api, api) || revision != _revision) {
      return;
    }
    if (_reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
      return;
    }
    // The reference lists are a second read, and a failure there is not a
    // failure of the list: the tiers fall back to "غير مصنّف" and the screen
    // still works, which is what the web does too.
    final tiers = await api.get('/internal/clients/classification-tiers');
    final lines = await api.get('/service-lines');
    if (!mounted || revision != _revision) return;
    setState(() {
      if (tiers.kind == ApiResultKind.ok) {
        _tiers = ClassificationTier.listFromJson(tiers.json);
      }
      if (lines.kind == ApiResultKind.ok) {
        _servicesFailed = false;
        _serviceLines = [
          for (final row in (lines.list ?? const []))
            if (row is Map<String, dynamic> &&
                (row['status']?.toString().toLowerCase() ?? 'active') ==
                    'active')
              row['name']?.toString() ?? '',
        ].where((name) => name.isNotEmpty).toList();
      } else {
        _servicesFailed = true;
        _serviceLines = const [];
      }
    });
  }

  Future<void> _create() async {
    if (_creating) return;
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final api = widget.api;
    setState(() {
      _creating = true;
      _message = null;
    });
    final result = await api.post(
      '/internal/clients',
      body: {
        'name': name,
        'classification_tier_id': _newTier,
        'onboarding_status': _newStage,
        'account_manager_user_id': null,
        'phone': _emptyToNull(_phone.text),
        'address': _emptyToNull(_address.text),
        'email': _emptyToNull(_email.text),
        'notes': _emptyToNull(_notes.text),
        'client_type': _emptyToNull(_clientType.text),
        'project_specs': _emptyToNull(_specs.text),
        'short_brief': _emptyToNull(_brief.text),
        'services': _services.toList(),
      },
    );
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _creating = false;
      if (result.kind == ApiResultKind.ok) {
        _message = _t(Cl.clientAdded);
        _showAdd = false;
        _services.clear();
        for (final controller in [
          _name,
          _clientType,
          _phone,
          _email,
          _address,
          _specs,
          _brief,
          _notes,
        ]) {
          controller.clear();
        }
        _newTier = null;
        _newStage = 'Prospect';
      } else {
        _message = _errorText(result);
      }
    });
    if (result.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
      return;
    }
    if (result.kind == ApiResultKind.ok) await _refresh();
  }

  Future<void> _archive(ErpClient client) async {
    final api = widget.api;
    setState(() {
      _busyClientId = client.id;
      _rowMessage = null;
    });
    final result = await api.post('/internal/clients/${client.id}/archive');
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _busyClientId = null;
      _confirmArchiveId = null;
      _rowMessage = result.kind == ApiResultKind.ok
          ? _s('${client.name}: تمت الأرشفة.', '${client.name} archived.')
          : _errorText(result);
    });
    if (result.kind == ApiResultKind.ok) await _refresh();
  }

  /// The web's permanent delete, with the web's own confirmation in front of
  /// it. It is never queued: offline it is refused and the line says so,
  /// because a delete replayed later can land on a record that has changed.
  Future<void> _delete(ErpClient client) async {
    final api = widget.api;
    setState(() {
      _busyClientId = client.id;
      _rowMessage = null;
    });
    final result = await api.delete('/internal/clients/${client.id}');
    if (!mounted || !identical(widget.api, api)) return;
    setState(() {
      _busyClientId = null;
      _confirmDeleteId = null;
      _rowMessage = switch (result.kind) {
        ApiResultKind.ok => _s(
          '${client.name}: اتحذف نهائيًا.',
          '${client.name} permanently deleted.',
        ),
        ApiResultKind.offline => _s(
          'مفيش اتصال. الحذف النهائي ما اتبعتش وما اتحفظش في الطابور — جرّب لما الخط يرجع.',
          'No connection. The permanent delete was not sent and is not queued - try again on a line.',
        ),
        _ => _errorText(result),
      };
    });
    if (result.kind == ApiResultKind.ok) await _refresh();
  }

  List<ErpClient> get _visible {
    final items = _reader.value?.$2?.items ?? const <ErpClient>[];
    final term = _search.text.trim().toLowerCase();
    return [
      for (final client in items)
        if ((term.isEmpty || client.name.toLowerCase().contains(term)) &&
            (_status.isEmpty || client.stage == _status))
          client,
    ];
  }

  String _tierName(int? tierId) {
    if (tierId == null) return _t(Cl.notClassified);
    for (final tier in _tiers) {
      if (tier.id == tierId) return tier.name;
    }
    return _s('مستوى #$tierId', 'Tier #$tierId');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final result = _reader.value?.$1;
      if (result?.kind == ApiResultKind.locked ||
          result?.kind == ApiResultKind.unauthorized) {
        return const SizedBox.shrink();
      }
      final refreshing = _reader.status == FinanceReadStatus.loading;
      final data = _reader.value?.$2;
      return FinancePageBody(
        eyebrow: _t(Cl.relationships),
        title: _t(Cl.clients),
        description: _t(Cl.subtitle),
        refreshLabel: refreshing ? _t(Cl.refreshing) : _t(Cl.refresh),
        onRefresh: refreshing ? null : _refresh,
        headingAction: FinanceButton(
          label: _showAdd ? _t(Cl.close) : _t(Cl.addClientPlus),
          onPressed: () => setState(() {
            _showAdd = !_showAdd;
            _message = null;
          }),
        ),
        children: [
          if (_message != null) ...[
            Text(
              _message!,
              style: const TextStyle(fontSize: 13, color: DesktopTokens.accent),
            ),
            const SizedBox(height: DesktopTokens.space16),
          ],
          if (widget.lastSync != null) ...[
            _freshnessLine(widget.lastSync!),
            const SizedBox(height: DesktopTokens.space16),
          ],
          if (_showAdd) ...[
            _buildAddPanel(),
            const SizedBox(height: DesktopTokens.space24),
          ],
          // The web draws the search box and the status filter first, then the
          // stage-count chips under them.
          _buildToolbar(data),
          const SizedBox(height: DesktopTokens.space12),
          _buildStageCounts(data),
          const SizedBox(height: DesktopTokens.space16),
          if (_rowMessage != null) ...[
            Text(
              _rowMessage!,
              style: const TextStyle(fontSize: 13, color: DesktopTokens.meta),
            ),
            const SizedBox(height: DesktopTokens.space12),
          ],
          _buildBody(result, refreshing),
        ],
      );
    },
  );

  /// The web's freshness pill: a dot, then "محدّث · متزامن" and the time.
  Widget _freshnessLine(DateTime at) {
    final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final minute = at.minute.toString().padLeft(2, '0');
    final meridiem = _arabic
        ? (at.hour < 12 ? 'ص' : 'م')
        : (at.hour < 12 ? 'AM' : 'PM');
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: DesktopTokens.accent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: DesktopTokens.space8),
        Text(
          _arabic
              ? 'محدّث · متزامن $hour:$minute $meridiem'
              : 'Updated · synced $hour:$minute $meridiem',
          style: const TextStyle(
            fontSize: 11.5,
            height: 1.45,
            color: DesktopTokens.accent,
          ),
        ),
      ],
    );
  }

  Widget _buildAddPanel() => FinancePanel(
    eyebrow: _t(Cl.newRelationship),
    title: _t(Cl.addClient),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The web's own order, field for field: the name takes the whole
        // width, التصنيف and المرحلة share the next row, the services picker is
        // the fourth block (not the last), then the type, the phone, the email,
        // and the three wide lines.
        ClientTextField(
          label: _t(Cl.clientName),
          controller: _name,
          hint: _t(Cl.clientNameHint),
        ),
        const SizedBox(height: DesktopTokens.space20),
        FinanceFormGrid(
          fields: [
            FinanceDropdown<int>(
              label: _t(Cl.classification),
              options: {
                0: _t(Cl.notClassifiedYet),
                for (final tier in _tiers) tier.id: tier.name,
              },
              value: _newTier ?? 0,
              onSelected: (value) =>
                  setState(() => _newTier = value == 0 ? null : value),
            ),
            FinanceDropdown<String>(
              label: _t(Cl.stage),
              options: {
                'Prospect': _t(Cl.stageProspect),
                'Onboarding': _t(Cl.stageOnboarding),
                'Active': _t(Cl.stageActive),
              },
              value: _newStage,
              onSelected: (value) => setState(() => _newStage = value),
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space20),
        _buildServicesPicker(),
        const SizedBox(height: DesktopTokens.space20),
        FinanceFormGrid(
          fields: [
            ClientTextField(
              label: _t(Cl.clientType),
              controller: _clientType,
              hint: _t(Cl.clientTypeHint),
            ),
            ClientTextField(
              label: _t(Cl.phone),
              controller: _phone,
              hint: _t(Cl.phoneHint),
              keyboardType: TextInputType.phone,
              ltr: true,
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space20),
        FinanceFormGrid(
          fields: [
            ClientTextField(
              label: _t(Cl.email),
              controller: _email,
              hint: _t(Cl.emailHint),
              keyboardType: TextInputType.emailAddress,
              ltr: true,
            ),
          ],
        ),
        const SizedBox(height: DesktopTokens.space20),
        ClientTextField(
          label: _t(Cl.address),
          controller: _address,
          hint: _t(Cl.addressHint),
        ),
        const SizedBox(height: DesktopTokens.space20),
        ClientTextField(
          label: _t(Cl.projectSpecs),
          controller: _specs,
          hint: _t(Cl.projectSpecsHint),
          lines: 2,
        ),
        const SizedBox(height: DesktopTokens.space20),
        ClientTextField(
          label: _t(Cl.shortBrief),
          controller: _brief,
          hint: _t(Cl.shortBriefHint),
          lines: 2,
        ),
        const SizedBox(height: DesktopTokens.space20),
        ClientTextField(
          label: _t(Cl.notes),
          controller: _notes,
          hint: _t(Cl.notesHint),
          lines: 2,
        ),
        const SizedBox(height: DesktopTokens.space20),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FinanceButton(
            label: _creating ? _t(Cl.saving) : _t(Cl.save),
            onPressed: _creating ? null : _create,
          ),
        ),
      ],
    ),
  );

  /// The web's own correction of 16 Dec: an empty box here read as a picker
  /// that would not open, so the reason is on the screen with the way out.
  Widget _buildServicesPicker() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _t(Cl.servicesProvided),
        style: const TextStyle(
          fontSize: 14,
          height: 1.5,
          fontWeight: FontWeight.w700,
          color: DesktopTokens.ink,
        ),
      ),
      const SizedBox(height: 8),
      if (_serviceLines.isEmpty)
        Row(
          children: [
            Text(
              _servicesFailed
                  ? _s('تعذّر تحميل خطوط الخدمة.', 'The service list could not be loaded.')
                  : _t(Cl.noServiceLines),
              style: const TextStyle(fontSize: 12.5, color: DesktopTokens.meta),
            ),
            const SizedBox(width: DesktopTokens.space12),
            FinanceButton(label: _t(Cl.refresh), onPressed: _refresh),
          ],
        )
      else
        Wrap(
          spacing: DesktopTokens.space20,
          runSpacing: DesktopTokens.space8,
          children: [
            for (final line in _serviceLines)
              _ServiceCheck(
                label: line,
                checked: _services.contains(line),
                onChanged: (on) => setState(() {
                  if (on) {
                    _services.add(line);
                  } else {
                    _services.remove(line);
                  }
                }),
              ),
          ],
        ),
    ],
  );

  /// The web's own toolbar: the search box across the page, the status filter
  /// under it, both full width, neither with a label over it - the words inside
  /// them say what they are.
  Widget _buildToolbar(ClientList? data) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ClientTextField(
        controller: _search,
        hint: _t(Cl.searchHint),
      ),
      const SizedBox(height: DesktopTokens.space12),
      FinanceDropdown<String>(
        label: '',
        options: {
          '': _t(Cl.allStatuses),
          for (final stage in {
            for (final client in data?.items ?? const <ErpClient>[])
              if (client.stage.isNotEmpty) client.stage,
          })
            stage: clientStageLabel(stage, _arabic),
        },
        value: _status,
        onSelected: (value) {
          setState(() => _status = value);
          _refresh();
        },
      ),
    ],
  );

  /// The web's count line above the cards: how many clients sit in each stage.
  /// It is a count of the rows already on the screen, not a second request.
  Widget _buildStageCounts(ClientList? data) {
    final items = data?.items ?? const <ErpClient>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final counts = <String, int>{};
    for (final client in items) {
      if (client.stage.isEmpty) continue;
      counts[client.stage] = (counts[client.stage] ?? 0) + 1;
    }
    final ordered = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Padding(
      padding: const EdgeInsets.only(bottom: DesktopTokens.space16),
      child: Wrap(
        spacing: DesktopTokens.space8,
        runSpacing: DesktopTokens.space8,
        alignment: WrapAlignment.end,
        children: [
          for (final entry in ordered)
            ClientChip(
              '${clientStageLabel(entry.key, _arabic)} · ${entry.value}',
            ),
        ],
      ),
    );
  }

  Widget _buildBody(ApiResult? result, bool refreshing) {
    if (refreshing && _reader.value?.$2 == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text(
            _t(Cl.loadingClients),
            style: const TextStyle(fontSize: 14, color: DesktopTokens.meta),
          ),
        ),
      );
    }
    if (result?.kind == ApiResultKind.offline) {
      // The client list is one of the types this PC carries, so the sentence
      // is the same one every other screen uses: nothing saved here yet, and
      // the first sync will bring it. "No cached clients" next to a strip that
      // says the saved copy is what you are looking at was two stories about
      // one missing line.
      return OfflineEmptyBody(arabic: _arabic, kind: OfflineClass.carried);
    }
    if (result?.kind == ApiResultKind.failed ||
        result?.kind == ApiResultKind.notFound) {
      return FinanceEmptyState(
        eyebrow: _s('خطأ', 'Error'),
        title: _t(Cl.errorTitle),
        description: _t(Cl.errorBody),
      );
    }
    final clients = _visible;
    if (clients.isEmpty) {
      // With no line the empty gallery is not "no clients": it is the shared
      // offline body, which says what this PC has.
      return FinanceEmptyState(
        eyebrow: _s('لا يوجد عملاء', 'No clients'),
        title: _t(Cl.emptyTitle),
        description: _t(Cl.emptyBody),
        offlineKind: OfflineClass.carried,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // The web's gallery is `repeat(auto-fill, minmax(300px, 1fr))`; the
        // same arithmetic here keeps the same number of cards per row at the
        // same window width.
        const gap = DesktopTokens.space16;
        final columns = ((width + gap) / (300 + gap)).floor().clamp(1, 6);
        final cardWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final client in clients)
              SizedBox(
                width: cardWidth,
                child: ClientCard(
                  client: client,
                  tierName: _tierName(client.tierId),
                  arabic: _arabic,
                  sinceLabel: clientDateTime(client.createdAt, _arabic),
                  busy: _busyClientId == client.id,
                  confirmingArchive: _confirmArchiveId == client.id,
                  confirmingDelete: _confirmDeleteId == client.id,
                  onOpen: () => widget.onOpen?.call(client.id),
                  onArchiveRequest: () =>
                      setState(() => _confirmArchiveId = client.id),
                  onArchive: () => _archive(client),
                  onDeleteRequest: () =>
                      setState(() => _confirmDeleteId = client.id),
                  onDelete: () => _delete(client),
                  onCancelConfirm: () => setState(() {
                    _confirmArchiveId = null;
                    _confirmDeleteId = null;
                  }),
                ),
              ),
          ],
        );
      },
    );
  }

  String _errorText(ApiResult result) => switch (result.kind) {
    ApiResultKind.offline => _s(
      'لا يوجد اتصال. لم تُرسل العملية.',
      'No connection. The request was not sent.',
    ),
    ApiResultKind.notFound => _s('السجل غير موجود.', 'Record not found.'),
    ApiResultKind.failed =>
      result.status == 403
          ? _s('مش مسموح لك بالإجراء ده.', 'Your account is not allowed to do that.')
          : _s('تعذّر إتمام العملية.', 'Could not complete the request.'),
    _ => '',
  };
}

String? _emptyToNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

class _ServiceCheck extends StatelessWidget {
  const _ServiceCheck({
    required this.label,
    required this.checked,
    required this.onChanged,
  });
  final String label;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onChanged(!checked),
    borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: Checkbox(
              value: checked,
              onChanged: (value) => onChanged(value ?? false),
              side: const BorderSide(color: DesktopTokens.controlEdge),
              activeColor: DesktopTokens.accent,
              checkColor: DesktopTokens.onAccent,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: DesktopTokens.secondary),
          ),
        ],
      ),
    ),
  );
}
