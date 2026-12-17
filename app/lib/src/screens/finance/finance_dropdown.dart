// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';

/// A desktop dropdown that opens below its field and keeps the web control's
/// content order. MenuAnchor owns focus traversal and outside-click dismissal.
class FinanceDropdown<T extends Object> extends StatefulWidget {
  const FinanceDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onSelected,
    this.enabled = true,
  });
  final String label;
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T> onSelected;
  final bool enabled;

  @override
  State<FinanceDropdown<T>> createState() => _FinanceDropdownState<T>();
}

class _FinanceDropdownState<T extends Object>
    extends State<FinanceDropdown<T>> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodyMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return MenuAnchor(
              onOpen: () => setState(() => _open = true),
              onClose: () => setState(() => _open = false),
              style: MenuStyle(
                backgroundColor: const WidgetStatePropertyAll(
                  DesktopTokens.raised,
                ),
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                elevation: const WidgetStatePropertyAll(0),
                minimumSize: WidgetStatePropertyAll(Size(width, 0)),
                maximumSize: WidgetStatePropertyAll(
                  Size(width, double.infinity),
                ),
                shape: const WidgetStatePropertyAll(
                  BeveledRectangleBorder(
                    side: BorderSide(color: DesktopTokens.controlEdge),
                  ),
                ),
              ),
              menuChildren: [
                for (final entry in widget.options.entries)
                  MenuItemButton(
                    onPressed: () => widget.onSelected(entry.key),
                    style: ButtonStyle(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 37)),
                      fixedSize: const WidgetStatePropertyAll(
                        Size.fromHeight(37),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 16),
                      ),
                      foregroundColor: WidgetStatePropertyAll(
                        widget.value == entry.key
                            ? DesktopTokens.canvas
                            : DesktopTokens.ink,
                      ),
                      backgroundColor: WidgetStatePropertyAll(
                        widget.value == entry.key ? DesktopTokens.info : null,
                      ),
                      textStyle: WidgetStatePropertyAll(text),
                      shape: const WidgetStatePropertyAll(
                        BeveledRectangleBorder(),
                      ),
                    ),
                    child: SizedBox(
                      width: width - 32,
                      child: Text(entry.value),
                    ),
                  ),
              ],
              builder: (context, controller, child) => Semantics(
                label: widget.label,
                expanded: _open,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: DesktopTokens.raised,
                    foregroundColor: DesktopTokens.ink,
                    minimumSize: const Size(0, 57),
                    padding: const EdgeInsetsDirectional.only(
                      start: 16,
                      end: 4,
                    ),
                    side: BorderSide(
                      color: _open
                          ? DesktopTokens.focus
                          : DesktopTokens.hairline,
                      width: _open ? 2 : 1,
                    ),
                    textStyle: text,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: !widget.enabled || widget.options.isEmpty
                      ? null
                      : () {
                          if (controller.isOpen) {
                            controller.close();
                          } else {
                            controller.open();
                          }
                        },
                  child: Row(
                    children: [
                      Expanded(child: Text(widget.options[widget.value] ?? '')),
                      const CustomPaint(size: Size(8, 7), painter: _Caret()),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Caret extends CustomPainter {
  const _Caret();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(1, 2)
        ..lineTo(4, 5)
        ..lineTo(7, 2),
      Paint()
        ..color = DesktopTokens.ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _Caret oldDelegate) => false;
}
