// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';

/// The pieces the human-resources screens share.
///
/// The web draws this section as one family: a small gold eyebrow, a 24px
/// title, one muted line under it, a hairline, then panels with an 18px radius
/// that lift off the canvas with a top edge. The finance screens already
/// encode that frame in [FinancePageBody]; these helpers are the parts the HR
/// pages add on top of it, so every page in the section is built from the same
/// measurements rather than from its own copy of them.

/// One panel: a lifted surface with an optional heading row.
class HrPanel extends StatelessWidget {
  const HrPanel({
    super.key,
    this.eyebrow,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(DesktopTokens.space24),
    this.child,
  });

  /// The small gold word over the title. The web puts one on every panel that
  /// belongs to a section (لوحة التحكم, الطلبات, الرواتب); a panel without one
  /// simply starts at its title.
  final String? eyebrow;
  final String? title;
  final Widget? trailing;
  final EdgeInsets padding;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        border: Border.all(color: DesktopTokens.topEdge),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [DesktopTokens.raised, DesktopTokens.column],
          stops: [0, .55],
        ),
        boxShadow: const [DesktopTokens.cardLift],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (eyebrow != null) ...[
            Text(
              eyebrow!,
              style: const TextStyle(
                color: DesktopTokens.accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: .3,
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (title != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: DesktopTokens.ink,
                      height: 1.4,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: DesktopTokens.space20),
          ],
          if (child != null) child!,
        ],
      ),
    );
  }
}

/// A heading between panels, with the same weight the web gives a section.
class HrSectionHeading extends StatelessWidget {
  const HrSectionHeading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: DesktopTokens.space12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: DesktopTokens.ink,
              height: 1.4,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

/// The gold button. One shape for the section's primary action, so the punch
/// and the save button cannot drift apart.
class HrGoldButton extends StatelessWidget {
  const HrGoldButton({
    super.key,
    required this.label,
    this.onPressed,
    this.expand = false,
    this.height = 48,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: DesktopTokens.accent,
        disabledBackgroundColor: DesktopTokens.overlay,
        foregroundColor: DesktopTokens.onAccent,
        disabledForegroundColor: DesktopTokens.meta,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
            .copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// A state pill: ملغية, تمت الموافقة, في الانتظار. Border-tinted, never filled,
/// which is how the web draws a status next to a date.
class HrPill extends StatelessWidget {
  const HrPill(this.text, {super.key, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      border: Border.all(color: color.withValues(alpha: 0.45)),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

/// A label on the leading side and its value on the trailing side, on one line.
/// The register card is made of these.
class HrKeyValue extends StatelessWidget {
  const HrKeyValue({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.valueSize = 15,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final double valueSize;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: DesktopTokens.meta,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(width: DesktopTokens.space16),
        Text(
          value,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamilyFallback: const ['Roboto'],
            color: valueColor ?? DesktopTokens.ink,
            fontSize: valueSize,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

/// A line of explanation under a heading or inside a panel. Muted, never
/// smaller than the smallest thing a person has to read.
class HrNote extends StatelessWidget {
  const HrNote(this.text, {super.key, this.color, this.size = 13});

  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: color ?? DesktopTokens.meta,
      fontSize: size,
      height: 1.6,
    ),
  );
}

/// A tinted strip inside a panel: the late minutes, a notice, an empty state.
/// The web uses it for the late line on a day card.
class HrStrip extends StatelessWidget {
  const HrStrip({
    super.key,
    required this.text,
    required this.color,
    this.icon,
  });

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      border: Border.all(color: color.withValues(alpha: 0.35)),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The hub's tiles. Four across on a desktop, which is what the web draws at
/// 1440: five tiles read as one row of four and one under it.
class HrTileGrid extends StatelessWidget {
  const HrTileGrid({super.key, required this.tiles, this.extent = 195});

  final List<Widget> tiles;
  final double extent;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 1180
          ? 4
          : box.maxWidth >= 880
          ? 3
          : box.maxWidth >= 520
          ? 2
          : 1;
      return GridView.builder(
        padding: EdgeInsets.zero,
        primary: false,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: DesktopTokens.space20,
          crossAxisSpacing: DesktopTokens.space20,
          mainAxisExtent: extent,
        ),
        itemCount: tiles.length,
        itemBuilder: (context, i) => tiles[i],
      );
    },
  );
}

/// One tile of the hub: title, one line of what it holds, and a footer count.
class HrTile extends StatelessWidget {
  const HrTile({
    super.key,
    required this.title,
    required this.description,
    required this.footer,
    this.onPressed,
  });

  final String title;
  final String description;
  final String footer;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DesktopTokens.raised,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(DesktopTokens.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: DesktopTokens.space12),
              Expanded(
                child: Text(
                  description,
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 13.5,
                    height: 1.6,
                  ),
                ),
              ),
              const Divider(height: 1, color: DesktopTokens.hairline),
              const SizedBox(height: DesktopTokens.space8),
              Text(
                footer,
                style: const TextStyle(
                  color: DesktopTokens.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row in a register: the name on the leading side, a figure on the trailing
/// side. Used by today's attendance register and the department lists.
class HrRow extends StatelessWidget {
  const HrRow({
    super.key,
    required this.title,
    this.trailing = '',
    this.trailingWidget,
    this.subtitle,
    this.pill,
    this.padding = const EdgeInsets.symmetric(vertical: 10),
  });

  final String title;
  final String? subtitle;
  final String trailing;
  final Widget? trailingWidget;
  final Widget? pill;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (pill != null) ...[const SizedBox(width: 12), pill!],
        const SizedBox(width: 12),
        if (trailingWidget != null)
          trailingWidget!
        else
          Text(
            trailing,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: DesktopTokens.secondary,
              fontSize: 13.5,
              height: 1.4,
              fontFamilyFallback: ['Roboto'],
            ),
          ),
      ],
    ),
  );
}

/// The empty state: one muted line where the rows would be. The web never
/// leaves a panel blank.
class HrEmpty extends StatelessWidget {
  const HrEmpty(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(
      text,
      style: const TextStyle(
        color: DesktopTokens.meta,
        fontSize: 13.5,
        height: 1.6,
      ),
    ),
  );
}

/// A punch span: the check-in, an arrow, the check-out.
///
/// The arrow is drawn, not typed. U+2192 is not in Cairo and it is not in
/// every Windows fallback either, so a string arrow renders as a box on the
/// machines this program actually runs on - the web gets away with it because
/// the browser falls back per glyph. A two-line painter cannot miss.
class HrSpanText extends StatelessWidget {
  const HrSpanText({
    super.key,
    required this.checkIn,
    required this.checkOut,
    this.color = DesktopTokens.secondary,
    this.size = 13.5,
    this.bold = false,
  });

  final String? checkIn;
  final String? checkOut;
  final Color color;
  final double size;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final style = TextStyle(
      color: color,
      fontSize: size,
      height: 1.4,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      fontFamilyFallback: const ['Roboto'],
    );
    Widget part(String? value) => Text(
      value == null || value.isEmpty ? '--' : value,
      textDirection: TextDirection.ltr,
      style: style,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        part(checkIn),
        const SizedBox(width: 7),
        CustomPaint(
          size: const Size(13, 9),
          painter: _SpanArrow(color: color, rtl: rtl),
        ),
        const SizedBox(width: 7),
        part(checkOut),
      ],
    );
  }
}

class _SpanArrow extends CustomPainter {
  const _SpanArrow({required this.color, required this.rtl});
  final Color color;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final middle = size.height / 2;
    final from = rtl ? size.width : 0.0;
    final to = rtl ? 0.0 : size.width;
    canvas.drawLine(Offset(from, middle), Offset(to, middle), paint);
    final head = rtl ? 4.0 : size.width - 4.0;
    canvas.drawPath(
      Path()
        ..moveTo(head, middle - 3)
        ..lineTo(to, middle)
        ..lineTo(head, middle + 3),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _SpanArrow old) =>
      old.color != color || old.rtl != rtl;
}

/// A labelled picker, drawn like [FinanceField]'s text box so a form of mixed
/// controls still reads as one grid. An empty value is the web's «غير مُسند».
class HrSelect extends StatelessWidget {
  const HrSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
    this.enabled = true,
    this.keyValue,
  });

  final String label;
  final String? value;

  /// The option's stored value and the word it is shown with. They are the
  /// same for a department (its id is the value, its name the word); a job
  /// title keeps its name as its value, exactly as the web's own form does.
  final List<({String value, String label})> options;
  final ValueChanged<String?>? onChanged;
  final String? hint;
  final bool enabled;
  final String? keyValue;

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
        Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: DesktopTokens.secondary,
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: SizedBox(
            height: 49,
            child: DropdownButtonFormField<String>(
              key: keyValue == null ? null : ValueKey(keyValue),
              initialValue: value,
              isExpanded: true,
              dropdownColor: DesktopTokens.overlay,
              style: const TextStyle(
                color: DesktopTokens.ink,
                fontSize: 14,
                fontFamily: 'Cairo',
                fontFamilyFallback: ['Cairo'],
              ),
              iconEnabledColor: DesktopTokens.meta,
              decoration: InputDecoration(
                filled: true,
                fillColor: colors.surface,
                hintText: hint,
                hintStyle: const TextStyle(
                  color: DesktopTokens.meta,
                  fontSize: 14,
                  fontFamily: 'Cairo',
                  fontFamilyFallback: ['Cairo'],
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: outline,
                enabledBorder: outline,
                focusedBorder: outline.copyWith(
                  borderSide: BorderSide(color: colors.primary),
                ),
              ),
              items: [
                for (final option in options)
                  DropdownMenuItem(
                    value: option.value,
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontFamilyFallback: ['Cairo'],
                      ),
                    ),
                  ),
              ],
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// A labelled check box: «تأمين اجتماعي — مُسجَّل» on the employee form.
class HrCheck extends StatelessWidget {
  const HrCheck({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.checkLabel,
  });

  final String label;
  final String? checkLabel;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: DesktopTokens.secondary,
        ),
      ),
      const SizedBox(height: 6),
      InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox(
                height: 24,
                width: 24,
                child: Checkbox(
                  value: value,
                  onChanged: (next) => onChanged(next ?? false),
                  side: const BorderSide(color: DesktopTokens.controlEdge),
                  activeColor: DesktopTokens.accent,
                  checkColor: DesktopTokens.onAccent,
                ),
              ),
              if (checkLabel != null) ...[
                const SizedBox(width: DesktopTokens.space8),
                Text(
                  checkLabel!,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: DesktopTokens.ink,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

// ---------------------------------------------------------------- formatting

/// A reference number inside an Arabic line: "#9", not "9#".
///
/// The hash and the digits are a left-to-right run inside a right-to-left
/// paragraph, and without an isolate the bidi algorithm lays the two pieces out
/// in the paragraph's direction, so the number lands on the wrong side of its
/// own hash. U+2066 (LRI) ... U+2069 (PDI) pins the run, the way the web's own
/// bidi helper does. One helper, because this is one bug and it appears
/// wherever a reference number does.
String hrRef(Object? reference) => '\u2066#$reference\u2069';

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// 19-12-2026, the way the web writes the register's own day.
String hrDay(String? iso) {
  if (iso == null || iso.isEmpty) return '--';
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  return '${date.day.toString().padLeft(2, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-${date.year}';
}

/// 20 ديسمبر 2026, the way the web writes a leave range.
String hrLongDay(String? iso) {
  if (iso == null || iso.isEmpty) return '--';
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  return '${date.day} ${_months[date.month - 1]} ${date.year}';
}

/// 3:05 م, the way the web writes the moment a request was sent.
String hrClock(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${date.hour < 12 ? 'ص' : 'م'}';
}

/// 4س 43د - the month's lateness, in the unit the web counts it in.
String hrMinutes(int minutes) {
  if (minutes <= 0) return '—';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest دقيقة';
  return '$hoursس $restد';
}

/// 13:43 → 13:44, or the dashes the web prints when one side is missing.
String hrSpan(String? checkIn, String? checkOut) =>
    '${checkIn == null || checkIn.isEmpty ? '--' : checkIn} → '
    '${checkOut == null || checkOut.isEmpty ? '--' : checkOut}';
