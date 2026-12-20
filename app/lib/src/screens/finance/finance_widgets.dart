// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';

/// Layout measurements for the finance page body. The shell supplies its own
/// header, rail, direction and language. This widget has neither of them.
class FinancePageBody extends StatefulWidget {
  const FinancePageBody({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.children,
    this.refreshLabel,
    this.onRefresh,
    this.headingAction,
    this.descriptionLines = 1,
  });

  final String eyebrow;
  final String title;
  final String description;
  final String? refreshLabel;
  final VoidCallback? onRefresh;
  final Widget? headingAction;
  final int descriptionLines;
  final List<Widget> children;

  @override
  State<FinancePageBody> createState() => _FinancePageBodyState();
}

class _FinancePageBodyState extends State<FinancePageBody> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = constraints.maxWidth < 640 ? 18.0 : 38.0;
        final content = SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(inset, 58, inset, 49),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FinanceEyebrow(widget.eyebrow),
              const SizedBox(height: 8),
              Text(widget.title, style: _style(context, 24, bold: true)),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: 48.0 + (widget.descriptionLines - 1) * 24,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.topStart,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: _description(context, widget.description),
                        ),
                      ),
                    ),
                  ),
                  if (widget.headingAction != null) ...[
                    const SizedBox(width: 24),
                    widget.headingAction!,
                  ],
                  if (widget.refreshLabel != null) ...[
                    SizedBox(width: widget.headingAction == null ? 24 : 12),
                    FinanceButton(
                      label: widget.refreshLabel!,
                      onPressed: widget.onRefresh,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: DesktopTokens.hairline),
              const SizedBox(height: 20),
              ...widget.children,
            ],
          ),
        );
        if (widget.refreshLabel == null) return content;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: content),
            AnimatedBuilder(
              animation: _scroll,
              builder: (context, _) {
                if (!_scroll.hasClients || _scroll.offset < 152) {
                  return const SizedBox.shrink();
                }
                return PositionedDirectional(
                  start: inset,
                  end: inset,
                  top: 0,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: DesktopTokens.canvas,
                      border: Border(
                        bottom: BorderSide(color: DesktopTokens.accent),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.title,
                              style: _style(context, 24, bold: true),
                            ),
                          ),
                          FinanceButton(
                            label: widget.refreshLabel!,
                            onPressed: widget.onRefresh,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class FinanceEyebrow extends StatelessWidget {
  const FinanceEyebrow(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: _style(
      context,
      12,
      bold: true,
    ).copyWith(color: Theme.of(context).colorScheme.primary),
  );
}

class FinancePanel extends StatelessWidget {
  const FinancePanel({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.child,
    this.trailing,
    this.headingGap = 49,
  });

  final String eyebrow;
  final String title;
  final Widget child;
  final Widget? trailing;
  final double headingGap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DesktopTokens.space32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        border: Border.all(color: DesktopTokens.topEdge),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [DesktopTokens.raised, DesktopTokens.column],
          stops: [0, .55],
        ),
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
                    FinanceEyebrow(eyebrow),
                    const SizedBox(height: 6),
                    Text(title, style: _style(context, 17, bold: true)),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          SizedBox(height: headingGap),
          child,
        ],
      ),
    );
  }
}

class FinanceCountChip extends StatelessWidget {
  const FinanceCountChip(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: DesktopTokens.accentSoft,
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesktopTokens.space8,
        vertical: DesktopTokens.space4,
      ),
      child: FinanceEyebrow(text),
    ),
  );
}

class FinanceButton extends StatelessWidget {
  const FinanceButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.surfaceContainerLowest,
        foregroundColor: colors.onSurface,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        side: const BorderSide(color: DesktopTokens.hairline),
        textStyle: _style(context, 15, bold: true),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

class FinanceField extends StatelessWidget {
  const FinanceField({
    super.key,
    required this.label,
    required this.controller,
    this.number = false,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final bool number;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: DesktopTokens.hairline),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: _style(context, 15, bold: true)),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: SizedBox(
            height: 49,
            child: TextField(
              controller: controller,
              enabled: enabled,
              keyboardType: number ? TextInputType.number : TextInputType.text,
              style: _style(context, 15),
              decoration: InputDecoration(
                filled: true,
                fillColor: colors.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: outline,
                enabledBorder: outline,
                focusedBorder: outline.copyWith(
                  borderSide: BorderSide(color: colors.primary),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// RTL uses the lead field on the right and maintains semantic reading order.
class FinanceFormGrid extends StatelessWidget {
  const FinanceFormGrid({super.key, required this.fields});

  final List<Widget> fields;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final stacked = constraints.maxWidth < 500;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < fields.length; i += stacked ? 1 : 2) ...[
            if (i > 0) const SizedBox(height: DesktopTokens.space40),
            if (stacked)
              fields[i]
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: fields[i]),
                  const SizedBox(width: DesktopTokens.space20),
                  Expanded(
                    child: i + 1 < fields.length
                        ? fields[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
          ],
        ],
      );
    },
  );
}

Widget _description(BuildContext context, String text) {
  final rtl = Directionality.of(context) == TextDirection.rtl;
  final separator = rtl ? '←' : '→';
  final pieces = text.split(separator);
  return Text.rich(
    TextSpan(
      children: [
        for (var i = 0; i < pieces.length; i++) ...[
          if (i > 0)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: CustomPaint(
                size: const Size(12, 9),
                painter: _FlowArrow(
                  rtl: rtl,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          TextSpan(text: pieces[i]),
        ],
      ],
    ),
    semanticsLabel: text,
    style: _style(context, 15, muted: true),
  );
}

class _FlowArrow extends CustomPainter {
  const _FlowArrow({required this.rtl, required this.color});
  final bool rtl;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final lead = rtl ? 1.0 : 11.0;
    final end = rtl ? 11.0 : 1.0;
    final shoulder = rtl ? 4.0 : 8.0;
    final middle = size.height / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawLine(Offset(lead, middle), Offset(end, middle), paint);
    canvas.drawPath(
      Path()
        ..moveTo(shoulder, middle - 3)
        ..lineTo(lead, middle)
        ..lineTo(shoulder, middle + 3),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _FlowArrow oldDelegate) =>
      oldDelegate.rtl != rtl || oldDelegate.color != color;
}

TextStyle _style(
  BuildContext context,
  double size, {
  bool bold = false,
  bool muted = false,
}) {
  final theme = Theme.of(context);
  return (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
    fontSize: size,
    height: 1.5,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    color: muted
        ? theme.colorScheme.onSurfaceVariant
        : theme.colorScheme.onSurface,
  );
}

/// Centered empty state in the current finance read-only pages. Null or
/// malformed data must not invoke this widget.
///
/// With no line it does not draw its own words at all: an empty state that
/// says "nothing here" while nothing was ever asked is the claim this round
/// removes. It draws the shared offline body instead, which says what this PC
/// has and what it does not. A page whose message is about a write that was
/// refused - a sentence that is true offline - passes [offlineAware] false.
class FinanceEmptyState extends StatelessWidget {
  const FinanceEmptyState({
    super.key,
    this.eyebrow = '',
    required this.title,
    required this.description,
    this.offlineAware = true,
    this.offlineKind = OfflineClass.notCarried,
  });
  /// Whether this empty state speaks for a read the line could not answer.
  /// False for a message about a refused write, which is true with no line.
  final bool offlineAware;

  /// Which of the shared offline sentences it draws instead of its own.
  final OfflineClass offlineKind;

  /// The line above the title. Empty where the web draws none - the panel's own
  /// eyebrow and title are the heading there, and a second line above the empty
  /// title would be this build's addition.
  final String eyebrow;
  final String title, description;

  /// The web's empty state is a strip, not loose text: the title and the
  /// sentence sit inside a tinted, hairlined box on the card. The words matched
  /// before this and the box did not, which is the difference a person reads as
  /// two different programs.
  @override
  Widget build(BuildContext context) {
    if (offlineAware && OfflineScope.isOffline(context)) {
      return OfflineEmptyBody(
        arabic: Directionality.of(context) == TextDirection.rtl,
        kind: offlineKind,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (eyebrow.isNotEmpty) ...[
            Center(child: FinanceEyebrow(eyebrow)),
            const SizedBox(height: 16),
          ],
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DesktopTokens.space24,
              vertical: DesktopTokens.space20,
            ),
            decoration: BoxDecoration(
              color: DesktopTokens.accentSoft.withValues(alpha: 0.35),
              border: Border.all(
                color: DesktopTokens.accent.withValues(alpha: 0.45),
              ),
              borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: _style(context, 17, bold: true),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: DesktopTokens.space12),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: _style(context, 13.5, muted: true),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class FinanceSurface extends StatelessWidget {
  const FinanceSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(DesktopTokens.space32),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      border: Border.all(color: DesktopTokens.topEdge),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [DesktopTokens.raised, DesktopTokens.column],
        stops: [0, .55],
      ),
    ),
    child: child,
  );
}
