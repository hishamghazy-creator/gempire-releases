// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../offline/offline_copy.dart';
import '../offline/offline_notice.dart';

/// The small shared pieces the communication screens are built from: a chip, a
/// compact icon button, a pill and the two-line empty state. Layout and pages
/// stay in their own files.
class CommChip extends StatelessWidget {
  const CommChip(this.text, {super.key, this.tone = CommTone.neutral, this.icon});

  final String text;
  final CommTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fill, ink, edge) = switch (tone) {
      CommTone.accent => (DesktopTokens.accentSoft, DesktopTokens.accent, DesktopTokens.accent),
      CommTone.ok => (const Color(0x1A4FA86B), const Color(0xFF9FD8B0), const Color(0x554FA86B)),
      CommTone.warn => (const Color(0x1AEDAF61), DesktopTokens.warning, const Color(0x55EDAF61)),
      CommTone.danger => (const Color(0x1AFF8E87), DesktopTokens.danger, const Color(0x55FF8E87)),
      CommTone.neutral => (DesktopTokens.overlay, DesktopTokens.secondary, DesktopTokens.hairline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: edge),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: ink),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: TextStyle(
              color: ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              fontVariations: const [FontVariation.weight(600)],
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of the web's `.data-table`: a header row on the sunken fill, then a
/// hairline under every row. The caller sizes each cell, so a header and its
/// rows cannot drift apart.
class CommTableRow extends StatelessWidget {
  const CommTableRow({super.key, required this.cells, this.header = false});

  final List<Widget> cells;
  final bool header;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: header ? DesktopTokens.sunken : null,
      border: const Border(bottom: BorderSide(color: DesktopTokens.hairline)),
    ),
    child: Row(children: cells),
  );
}

/// One cell of a [CommTableRow]. A null [width] takes the row's free space;
/// a width pins the column so two tables on two pages line up the same way.
class CommCell extends StatelessWidget {
  const CommCell(
    this.text, {
    super.key,
    this.width,
    this.head = false,
    this.color,
    this.strong = false,
  });

  final String text;
  final double? width;
  final bool head;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final child = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color ?? (head ? DesktopTokens.meta : DesktopTokens.ink),
        fontSize: head ? 11 : 12.5,
        fontWeight: head || strong ? FontWeight.w700 : FontWeight.w400,
      ),
    );
    return width == null ? Expanded(child: child) : SizedBox(width: width, child: child);
  }
}

enum CommTone { neutral, accent, ok, warn, danger }

/// A 34px square icon button that matches the shell's own buttons rather than
/// Material's default 48px touch target, which is too heavy in a dense list.
class CommIconButton extends StatelessWidget {
  const CommIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.selected = false,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final ink = onPressed == null
        ? DesktopTokens.meta.withValues(alpha: 0.45)
        : danger
        ? DesktopTokens.danger
        : selected
        ? DesktopTokens.accent
        : DesktopTokens.secondary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: selected ? DesktopTokens.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onPressed,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 18, color: ink),
          ),
        ),
      ),
    );
  }
}

/// A single-line field styled like the finance pages' fields, for search boxes
/// and the compose recipients.
class CommField extends StatelessWidget {
  const CommField({
    super.key,
    required this.controller,
    this.hint,
    this.prefixIcon,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.height = 40,
  });

  final TextEditingController controller;
  final String? hint;
  final IconData? prefixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: DesktopTokens.hairline),
    );
    return SizedBox(
      height: height,
      child: TextField(
        controller: controller,
        enabled: enabled,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: const TextStyle(color: DesktopTokens.ink, fontSize: 13.5),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: DesktopTokens.sunken,
          hintText: hint,
          hintStyle: const TextStyle(color: DesktopTokens.meta, fontSize: 13),
          prefixIcon: prefixIcon == null
              ? null
              : Icon(prefixIcon, size: 17, color: DesktopTokens.meta),
          prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: outline,
          enabledBorder: outline,
          focusedBorder: outline.copyWith(
            borderSide: const BorderSide(color: DesktopTokens.accent),
          ),
        ),
      ),
    );
  }
}

/// Eyebrow + title + one muted line, the shape every page in this app opens
/// with. Sits inside the shell, so it has no bar of its own.
class CommHeading extends StatelessWidget {
  const CommHeading({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.trailing = const [],
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  color: DesktopTokens.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontVariations: [FontVariation.weight(700)],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation.weight(800)],
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: const TextStyle(color: DesktopTokens.meta, fontSize: 13, height: 1.5),
                ),
              ],
            ],
          ),
        ),
        for (final widget in trailing) ...[const SizedBox(width: 10), widget],
      ],
    );
  }
}

/// The web's freshness pill: a dot, then `محدّث · متزامن` and the time it
/// last synced. The projects and clients lists draw the same pill from their
/// own files; this one is the communication module's copy so the center can
/// print it without reaching into another page's widget.
class CommFreshness extends StatelessWidget {
  const CommFreshness({super.key, required this.at, required this.arabic});

  final DateTime at;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final minute = at.minute.toString().padLeft(2, '0');
    final meridiem = arabic
        ? (at.hour < 12 ? 'ص' : 'م')
        : (at.hour < 12 ? 'AM' : 'PM');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(color: DesktopTokens.accent, shape: BoxShape.circle),
        ),
        const SizedBox(width: DesktopTokens.space8),
        Text(
          arabic
              ? 'محدّث · متزامن $hour:$minute $meridiem'
              : 'Updated · synced $hour:$minute $meridiem',
          style: const TextStyle(fontSize: 11.5, height: 1.45, color: DesktopTokens.accent),
        ),
      ],
    );
  }
}

/// The centred "nothing here yet" block: an eyebrow, a line, and what to do.
class CommEmpty extends StatelessWidget {
  const CommEmpty({
    super.key,
    required this.eyebrow,
    required this.title,
    this.description,
    this.icon,
  });

  final String eyebrow;
  final String title;
  final String? description;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // None of the communication screens' data is a type the sync engine
    // carries, so with no line there is nothing here and nothing coming: the
    // shared body says that, instead of an empty inbox that reads as an inbox
    // with no mail.
    if (OfflineScope.isOffline(context)) {
      return OfflineEmptyBody(
        arabic: Directionality.of(context) == TextDirection.rtl,
        kind: OfflineClass.notCarried,
      );
    }
    return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 26, color: DesktopTokens.meta),
            const SizedBox(height: 12),
          ],
          Text(
            eyebrow,
            style: const TextStyle(
              color: DesktopTokens.accent,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              fontVariations: [FontVariation.weight(700)],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: DesktopTokens.ink,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              fontVariations: [FontVariation.weight(700)],
            ),
          ),
          if (description != null) ...[
            const SizedBox(height: 6),
            Text(
              description!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5, height: 1.5),
            ),
          ],
        ],
      ),
    ),
    );
  }
}

/// `٣ ديسمبر ٢٠٢٦` is the rail's own Arabic date; a mail list also needs the
/// time, and this keeps it in one place for the whole communication module.
String commWhen(DateTime? value, {required bool arabic}) {
  if (value == null) return '—';
  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return arabic ? '$day/$month/${local.year} · $hour:$minute' : '${local.year}-$month-$day $hour:$minute';
}

/// The web's date and time for a table row, exactly as `L.DateBidi` writes it:
/// `19 ديسمبر 2026، 11:32 ص` in Arabic and `Dec 19, 2026 at 11:32 AM` in
/// English, wrapped in bidi isolates so the Arabic words and the numbers keep
/// their order inside a right-to-left line.
String commStamp(DateTime? value, {required bool arabic}) {
  if (value == null) return '—';
  final local = value.toLocal();
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  const monthsEn = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  if (arabic) {
    final meridiem = local.hour < 12 ? 'ص' : 'م';
    return '\u2068${local.day} ${months[local.month - 1]} ${local.year}، $hour12:$minute $meridiem\u2069';
  }
  final meridiem = local.hour < 12 ? 'AM' : 'PM';
  return '${monthsEn[local.month - 1]} ${local.day}, ${local.year} at $hour12:$minute $meridiem';
}

String commDay(DateTime? value, {required bool arabic}) {
  if (value == null) return '—';
  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return arabic ? '$day/$month/${local.year}' : '${local.year}-$month-$day';
}

/// A button or dropdown text style that keeps the shell's own font.
///
/// `styleFrom(textStyle: TextStyle(...))` replaces the whole text style, font
/// family included, and an Arabic label then draws as empty boxes on Windows.
/// Every button in this module builds its label style here instead, so the
/// family and its fallback come from the theme and only size and weight change.
TextStyle commTextStyle(
  BuildContext context, {
  double size = 12.5,
  FontWeight weight = FontWeight.w700,
  Color? color,
}) {
  final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
  return base.copyWith(
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    color: color,
  );
}

/// A reference number for an Arabic line: "#12" wrapped in a left-to-right
/// isolate (U+2066 ... U+2069) so the hash stays before the digits instead of
/// being flipped to "12#". The web does the same with its own DateBidi family.
String commRef(Object id) => '\u2066#$id\u2069';
