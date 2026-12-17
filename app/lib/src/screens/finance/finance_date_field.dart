// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../design/desktop_tokens.dart';

class FinanceDateField extends StatelessWidget {
  const FinanceDateField({
    super.key,
    required this.label,
    required this.date,
    this.onChanged,
  });
  final String label;
  final DateTime date;
  final ValueChanged<DateTime>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = DateFormat('MM/dd/yyyy', 'en_US').format(date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: DesktopTokens.raised,
              side: const BorderSide(color: DesktopTokens.hairline),
              textStyle: theme.textTheme.bodyMedium,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              minimumSize: const Size(0, 49),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: onChanged == null
                ? null
                : () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(1),
                      lastDate: DateTime(9999, 12, 31),
                    );
                    if (context.mounted && picked != null) {
                      onChanged?.call(picked);
                    }
                  },
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                Expanded(child: Text(shown, textDirection: TextDirection.ltr)),
                const CustomPaint(size: Size(14, 14), painter: _Calendar()),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Calendar extends CustomPainter {
  const _Calendar();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = DesktopTokens.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromLTRBR(2, 3, 12, 12, const Radius.circular(1)),
      pen,
    );
    canvas.drawLine(const Offset(2, 6), const Offset(12, 6), pen);
    canvas.drawLine(const Offset(5, 1), const Offset(5, 4), pen);
    canvas.drawLine(const Offset(9, 1), const Offset(9, 4), pen);
  }

  @override
  bool shouldRepaint(covariant _Calendar oldDelegate) => false;
}
