// Keep the same Material import as the application dependency.
// ignore_for_file: deprecated_member_use

/// The web's own quick-access panel: "اختر ما يظهر في الوصول السريع".
///
/// The browser opens it from two controls on the Home card - إضافة and تخصيص -
/// and lists the pages the signed-in person may open, grouped by the rail's own
/// groups, each with a checkbox. This is that panel, with the same words, over
/// the same rail.
///
/// One difference, said out loud rather than hidden: the web keeps the choice
/// on the account, so the tiles follow the person to another browser. This
/// build keeps it on the PC, next to the other display choices, because the
/// desktop has no write for that preference.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../shell/workspace_chrome.dart';
import '../finance/finance_widgets.dart';

class QuickAccessPicker extends StatefulWidget {
  const QuickAccessPicker({
    super.key,
    required this.rail,
    required this.selected,
    required this.arabic,
    this.openable = const <String>{},
  });

  /// The server's rail: the groups and the rows are the web's own, in its
  /// order, so a page the person can open here is a page the web offers too.
  final NavRail rail;
  final Set<String> selected;
  final bool arabic;

  /// The routes this build draws a screen for. A page with no screen behind it
  /// is not offered: a tile that opens a stated gap is worse than one that is
  /// not on the card.
  final Set<String> openable;

  @override
  State<QuickAccessPicker> createState() => _QuickAccessPickerState();
}

class _QuickAccessPickerState extends State<QuickAccessPicker> {
  late final Set<String> _chosen = {...widget.selected};

  String _t(String ar, String en) => widget.arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final rows = <NavRow>[
      ...widget.rail.standalone,
      for (final group in widget.rail.groups) ...group.rows,
    ];
    final groups = <String, List<NavRow>>{};
    for (final row in rows) {
      if (widget.openable.isNotEmpty && !widget.openable.contains(row.route)) {
        continue;
      }
      groups.putIfAbsent(row.groupCode, () => []).add(row);
    }
    return Dialog(
      backgroundColor: DesktopTokens.raised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        side: const BorderSide(color: DesktopTokens.topEdge),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(DesktopTokens.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(
                            'اختر ما يظهر في الوصول السريع',
                            'Choose what appears in quick access',
                          ),
                          style: const TextStyle(
                            color: DesktopTokens.ink,
                            fontSize: 17,
                            height: 1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _t(
                            'تظهر هنا الصفحات المتاحة لك حسب صلاحياتك فقط.',
                            'Only the pages your permissions open are listed here.',
                          ),
                          style: const TextStyle(
                            color: DesktopTokens.meta,
                            fontSize: 12.5,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: DesktopTokens.space12),
                  FinanceButton(
                    label: _t('تم', 'Done'),
                    onPressed: () => Navigator.of(context).pop(_chosen),
                  ),
                ],
              ),
              const SizedBox(height: DesktopTokens.space16),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in groups.entries) ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            top: DesktopTokens.space8,
                            bottom: DesktopTokens.space4,
                          ),
                          child: Text(
                            entry.value.first.groupLabel(
                              widget.arabic ? 'ar' : 'en',
                            ),
                            style: const TextStyle(
                              color: DesktopTokens.accent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (final row in entry.value)
                          _PickRow(
                            label: row.label(widget.arabic ? 'ar' : 'en'),
                            icon: row.icon,
                            checked: _chosen.contains(row.route),
                            onChanged: (on) => setState(() {
                              if (on) {
                                _chosen.add(row.route);
                              } else {
                                _chosen.remove(row.route);
                              }
                            }),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.label,
    required this.icon,
    required this.checked,
    required this.onChanged,
  });

  final String label;
  final String icon;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onChanged(!checked),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Checkbox(
            value: checked,
            onChanged: (value) => onChanged(value ?? false),
            activeColor: DesktopTokens.accent,
            side: const BorderSide(color: DesktopTokens.controlEdge),
            visualDensity: VisualDensity.compact,
          ),
          workspaceIcon(icon, 16, DesktopTokens.accent),
          const SizedBox(width: DesktopTokens.space8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: DesktopTokens.ink,
                fontSize: 13.5,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
