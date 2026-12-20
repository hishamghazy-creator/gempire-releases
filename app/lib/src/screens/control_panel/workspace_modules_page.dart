/// وحدات مساحة العمل, the web's `/control-panel/workspace-modules` page.
///
/// Every module the workspace can show, what it does, and the count under the
/// table. The list is seeded by the server; the page reads it and draws it.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../shell/desktop_shell.dart';
import 'control_panel_kit.dart';

class ControlPanelWorkspaceModulesPage extends StatefulWidget {
  const ControlPanelWorkspaceModulesPage({super.key, required this.api});

  final PageApi api;

  @override
  State<ControlPanelWorkspaceModulesPage> createState() =>
      _ControlPanelWorkspaceModulesPageState();
}

class _ControlPanelWorkspaceModulesPageState extends State<ControlPanelWorkspaceModulesPage> {
  List<Map<String, dynamic>> _modules = const [];
  bool _loading = true;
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
    final result = await widget.api.get('/workspace/modules');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _modules = cpRows(result.json);
        _note = null;
      } else {
        _note = switch (result.kind) {
          ApiResultKind.offline => _t(
            'مفيش اتصال. الصفحة دي بتقرا من السيرفر.',
            'No connection. This page reads from the server.',
          ),
          _ => _t('مقدرناش نقرا وحدات مساحة العمل.', "Couldn't load the workspace modules"),
        };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return CpPage(
      eyebrow: _t('لوحة التحكم', 'Control Panel'),
      title: _t('وحدات مساحة العمل', 'Workspace modules'),
      subtitle: _t(
        'كل وحدة مساحة العمل تقدر تعرضها، ووظيفتها، وفين بيتحدد ظهورها.',
        'Every module the workspace can show, what it is, and where its visibility is set.',
      ),
      actions: [
        CpButton(
          _t('الظهور', 'Visibility'),
          onPressed: () => ShellNavigator.maybeOf(context)?.open('/control-panel/workspace-visibility'),
        ),
        CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load),
      ],
      children: [
        if (_note != null) CpNote(_note!),
        CpSurface(
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
              )
            else ...[
              CpTable(
                columns: [
                  CpColumn(_t('الكود', 'Code'), flex: 2),
                  CpColumn(_t('الوحدة', 'Module'), flex: 2),
                  CpColumn(_t('وظيفتها', 'What it does'), flex: 7),
                ],
                rows: [
                  for (final module in _modules)
                    [
                      CpCell(cpStr(cpField(module, const ['code', 'key'])), muted: true),
                      CpCell(cpStr(cpField(module, const ['name', 'title'])), strong: true),
                      CpCell(cpStr(cpField(module, const ['description', 'summary']))),
                    ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _t('${_modules.length} وحدة', '${_modules.length} modules'),
                style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
