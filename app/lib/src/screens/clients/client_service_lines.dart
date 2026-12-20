// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../finance/finance_widgets.dart';
import 'client_data.dart';
import 'client_strings.dart';
import 'client_widgets.dart';

/// The web's «خطوط الخدمة» card: every service line this client buys, the
/// projects sitting under each one, and the one control that adds a line.
///
/// The card owns nothing but its own form state. Reading and writing go back to
/// the page, which holds the [PageApi]: that is how a card cannot invent an
/// endpoint, and how the page can reload exactly what the server accepted.
///
/// The web's own layout is kept: the eyebrow, the title, the «إضافة خدمة»
/// button on the heading row, then one bordered sub-card per service with the
/// word «الخدمة» over its name, its three actions, and its projects under a
/// hairline. A service with no projects says so; a client with no services
/// shows the web's three-line empty state.
class ClientServiceLinesCard extends StatefulWidget {
  const ClientServiceLinesCard({
    super.key,
    required this.services,
    required this.catalog,
    required this.projects,
    required this.loading,
    required this.arabic,
    required this.onAdd,
    required this.onRename,
    required this.onDelete,
  });

  final List<ClientService> services;
  final List<ServiceLineOption> catalog;
  final List<ClientProject> projects;
  final bool loading;
  final bool arabic;

  /// Each returns an error sentence to show under the form, or null on success.
  /// The page has already reloaded by then, so a success needs no words here.
  final Future<String?> Function(String serviceLineName) onAdd;
  final Future<String?> Function(ClientService service, String name) onRename;
  final Future<String?> Function(ClientService service) onDelete;

  @override
  State<ClientServiceLinesCard> createState() => _ClientServiceLinesCardState();
}

class _ClientServiceLinesCardState extends State<ClientServiceLinesCard> {
  bool _adding = false;
  bool _busy = false;
  String? _message;
  String? _choice;

  int? _renamingId;
  final _rename = TextEditingController();
  int? _confirmDeleteId;

  String _t(Word w) => widget.arabic ? w.ar : w.en;

  @override
  void dispose() {
    _rename.dispose();
    super.dispose();
  }

  Future<void> _submitAdd() async {
    final name = _choice;
    if (name == null || name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await widget.onAdd(name);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = error;
      if (error == null) {
        _adding = false;
        _choice = null;
      }
    });
  }

  Future<void> _submitRename(ClientService service) async {
    final name = _rename.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await widget.onRename(service, name);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = error;
      if (error == null) _renamingId = null;
    });
  }

  Future<void> _submitDelete(ClientService service) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await widget.onDelete(service);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = error;
      _confirmDeleteId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = widget.catalog;
    return FinancePanel(
      eyebrow: _t(Cl.serviceLines),
      title: _t(Cl.servicesTitle),
      trailing: FinanceButton(
        label: _t(Cl.addService),
        onPressed: widget.loading || _busy
            ? null
            : () => setState(() {
                _adding = !_adding;
                _message = null;
              }),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_adding) ...[
            _addForm(catalog),
            const SizedBox(height: DesktopTokens.space20),
          ],
          if (_message != null) ...[
            Text(
              _message!,
              style: const TextStyle(fontSize: 13, color: DesktopTokens.accent),
            ),
            const SizedBox(height: DesktopTokens.space12),
          ],
          if (widget.loading)
            Text(
              _t(Cl.loading),
              style: const TextStyle(fontSize: 13, color: DesktopTokens.meta),
            )
          else if (widget.services.isEmpty)
            _emptyState()
          else
            for (final service in widget.services) ...[
              _serviceCard(service),
              const SizedBox(height: DesktopTokens.space16),
            ],
        ],
      ),
    );
  }

  /// The web's add form: a label «خط الخدمة», the catalogue in a picker, the
  /// submit that says «إضافة خدمة» again, and «إغلاق» to put it away.
  Widget _addForm(List<ServiceLineOption> catalog) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(DesktopTokens.space16),
      decoration: BoxDecoration(
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _t(Cl.serviceLine),
            style: (theme.textTheme.labelMedium ?? const TextStyle()).copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: DesktopTokens.secondary,
            ),
          ),
          const SizedBox(height: DesktopTokens.space8),
          Wrap(
            spacing: DesktopTokens.space12,
            runSpacing: DesktopTokens.space12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: DropdownButtonFormField<String>(
                  key: const ValueKey('client-service-line-picker'),
                  initialValue: _choice,
                  isExpanded: true,
                  dropdownColor: DesktopTokens.overlay,
                  style: const TextStyle(
                    color: DesktopTokens.ink,
                    fontSize: 14,
                    fontFamily: 'Cairo',
                    fontFamilyFallback: ['Cairo'],
                  ),
                  decoration: InputDecoration(
                    hintText: _t(Cl.chooseServiceLine),
                    hintStyle: const TextStyle(
                      color: DesktopTokens.meta,
                      fontFamily: 'Cairo',
                      fontFamilyFallback: ['Cairo'],
                    ),
                    filled: true,
                    fillColor: DesktopTokens.column,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: DesktopTokens.hairline,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: DesktopTokens.hairline,
                      ),
                    ),
                  ),
                  items: [
                    for (final line in catalog)
                      DropdownMenuItem(
                        value: line.name,
                        child: Text(
                          line.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontFamilyFallback: ['Cairo'],
                          ),
                        ),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _choice = value),
                ),
              ),
              FinanceButton(
                label: _t(Cl.addService),
                onPressed: _busy || _choice == null ? null : _submitAdd,
              ),
              ClientSmallButton(
                label: _t(Cl.close),
                onPressed: () => setState(() => _adding = false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyState() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _t(Cl.noServicesTitle),
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: DesktopTokens.ink,
        ),
      ),
      const SizedBox(height: DesktopTokens.space8),
      Text(
        _t(Cl.noServicesBody),
        style: const TextStyle(
          fontSize: 13,
          height: 1.7,
          color: DesktopTokens.meta,
        ),
      ),
      const SizedBox(height: DesktopTokens.space4),
      Text(
        _t(Cl.noServicesHint),
        style: const TextStyle(
          fontSize: 13,
          height: 1.7,
          color: DesktopTokens.meta,
        ),
      ),
    ],
  );

  Widget _serviceCard(ClientService service) {
    final projects = [
      for (final project in widget.projects)
        if (project.serviceId == service.id) project,
    ];
    final renaming = _renamingId == service.id;
    return Container(
      padding: const EdgeInsets.all(DesktopTokens.space20),
      decoration: BoxDecoration(
        border: Border.all(color: DesktopTokens.cardRim),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        color: DesktopTokens.raised,
        boxShadow: const [DesktopTokens.cardLift],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t(Cl.service),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .4,
                        color: DesktopTokens.meta,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      service.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DesktopTokens.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DesktopTokens.space12),
              Wrap(
                spacing: DesktopTokens.space8,
                runSpacing: DesktopTokens.space8,
                children: [
                  ClientSmallButton(
                    label: _t(Cl.edit),
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _renamingId = renaming ? null : service.id;
                            _rename.text = service.name;
                            _confirmDeleteId = null;
                          }),
                  ),
                  ClientSmallButton(
                    label: _t(Cl.delete),
                    danger: true,
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _confirmDeleteId = _confirmDeleteId == service.id
                                ? null
                                : service.id;
                            _renamingId = null;
                          }),
                  ),
                ],
              ),
            ],
          ),
          if (renaming) ...[
            const SizedBox(height: DesktopTokens.space12),
            Row(
              children: [
                Expanded(
                  child: ClientTextField(
                    label: _t(Cl.serviceLine),
                    controller: _rename,
                  ),
                ),
                const SizedBox(width: DesktopTokens.space12),
                FinanceButton(
                  label: _busy ? _t(Cl.saving) : _t(Cl.save),
                  onPressed: _busy ? null : () => _submitRename(service),
                ),
              ],
            ),
          ],
          if (_confirmDeleteId == service.id) ...[
            const SizedBox(height: DesktopTokens.space12),
            Wrap(
              spacing: DesktopTokens.space8,
              runSpacing: DesktopTokens.space8,
              children: [
                ClientSmallButton(
                  label: _t(Cl.delete),
                  danger: true,
                  onPressed: _busy ? null : () => _submitDelete(service),
                ),
                ClientSmallButton(
                  label: _t(Cl.cancel),
                  onPressed: () => setState(() => _confirmDeleteId = null),
                ),
              ],
            ),
          ],
          const SizedBox(height: DesktopTokens.space16),
          // The projects are the service line's own children, so they are
          // drawn inside it: an inset well under the line's name, never a
          // second flat list that could belong to the client at large.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              DesktopTokens.space16,
              DesktopTokens.space8,
              DesktopTokens.space16,
              DesktopTokens.space8,
            ),
            decoration: BoxDecoration(
              color: DesktopTokens.sunken,
              border: Border.all(color: DesktopTokens.hairline),
              borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
            ),
            child: projects.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  _t(Cl.noProjectsInService),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: DesktopTokens.meta,
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final project in projects)
                    Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: DesktopTokens.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: DesktopTokens.space12),
                    ClientChip(
                      project.status.isEmpty
                          ? _t(Cl.loading)
                          : clientProjectStatusLabel(
                              project.status,
                              widget.arabic,
                            ),
                      tone: project.status == 'Active'
                          ? ClientChipTone.accent
                          : ClientChipTone.warning,
                    ),
                  ],
                ),
              ),
                ],
              ),
          ),
        ],
      ),
    );
  }
}
