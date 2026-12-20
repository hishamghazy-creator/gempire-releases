/// The parts the لوحة التحكم pages are built from, and the tolerant parsing
/// they read the server with.
///
/// Every one of these pages stands for a page the live web already draws, so
/// the shapes here are the web's shapes: a page heading with an eyebrow, a
/// title and one muted paragraph; a surface per topic with its own eyebrow,
/// title, note and body; the two tables the web uses (`clients-table` for rows
/// with actions, `data-table` for a key/value sheet); the status tag with its
/// success and danger tones; and the empty panel the web shows in place of a
/// table.
///
/// The parsing is deliberately forgiving about field spelling. The backend's
/// names are snake_case (`run_type`, `started_at`), the compiled web client's
/// are PascalCase, and a page that blanks out because a key arrived in the
/// other spelling is worse than one that reads it. A missing field is null,
/// never an invented value.
library;

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';

// ---------------------------------------------------------------------------
// Reading the server's answers
// ---------------------------------------------------------------------------

Map<String, dynamic>? cpMap(Object? value) => value is Map<String, dynamic>
    ? value
    : (value is Map ? Map<String, dynamic>.from(value) : null);

/// The rows of a list answer: a bare array, or the `items` envelope the staff
/// endpoints use. Both are accepted here for the same reason the projects page
/// accepts both.
List<Map<String, dynamic>> cpRows(Object? json) {
  final list = json is List ? json : (json is Map ? json['items'] : null);
  if (list is! List) return const [];
  return [
    for (final row in list)
      if (cpMap(row) case final map?) map,
  ];
}

/// One field under any of the spellings it may arrive in.
Object? cpField(Map<String, dynamic> row, List<String> keys) {
  for (final key in keys) {
    final value = row[key];
    if (value != null) return value;
  }
  return null;
}

String cpStr(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  if (value is String) return value.isEmpty ? fallback : value;
  return '$value';
}

String? cpStrOrNull(Object? value) {
  final text = cpStr(value);
  return text.isEmpty ? null : text;
}

int cpInt(Object? value, [int fallback = 0]) => switch (value) {
  final int v => v,
  final num v => v.toInt(),
  final String v => int.tryParse(v) ?? fallback,
  _ => fallback,
};

int? cpIntOrNull(Object? value) => value == null ? null : cpInt(value);

bool cpBool(Object? value, [bool fallback = false]) => switch (value) {
  final bool v => v,
  final num v => v != 0,
  final String v => v == 'true' || v == '1',
  _ => fallback,
};

DateTime? cpDate(Object? value) => value is String ? DateTime.tryParse(value) : null;

/// A moment the way the web writes one: `19 ديسمبر 2026، 11:00 م` in Arabic and
/// `19 Dec 2026, 11:00 PM` in English. The web's own separator and day-period
/// letters are kept; nothing here is a second date style.
String cpWhen(Object? iso, bool arabic, {String dash = '—'}) {
  final text = cpStr(iso);
  if (text.isEmpty) return dash;
  final at = DateTime.tryParse(text)?.toLocal();
  if (at == null) return text;
  const arabicMonths = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  const englishMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hour12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final minute = at.minute.toString().padLeft(2, '0');
  final day = at.day;
  if (arabic) {
    final period = at.hour < 12 ? 'ص' : 'م';
    // The web wraps the whole stamp in a bidi isolate (U+2068 … U+2069); without
    // it the reader sees the day period in front of the time.
    return '\u2068$day ${arabicMonths[at.month - 1]} ${at.year}، $hour12:$minute $period\u2069';
  }
  final period = at.hour < 12 ? 'AM' : 'PM';
  return '$day ${englishMonths[at.month - 1]} ${at.year}, $hour12:$minute $period';
}

/// The clock alone, as the schedule sheet prints it (`23:00:00`).
String cpClock(Object? value, {String dash = '—'}) {
  final text = cpStr(value);
  if (text.isEmpty) return dash;
  return text;
}

/// A file size as the web prints it: `3.08 MB`, `689.1 KB`, `-` when the run
/// wrote no file.
String cpSize(Object? bytes, {String dash = '-'}) {
  final value = cpIntOrNull(bytes);
  if (value == null || value <= 0) return dash;
  if (value >= 1024 * 1024) return '${(value / (1024 * 1024)).toStringAsFixed(2)} MB';
  if (value >= 1024) return '${(value / 1024).toStringAsFixed(1)} KB';
  return '$value B';
}

// ---------------------------------------------------------------------------
// The page
// ---------------------------------------------------------------------------

/// One لوحة التحكم page: the web's `page-heading` (eyebrow, title, muted
/// paragraph, actions) over a scrolling column of surfaces.
class CpPage extends StatelessWidget {
  const CpPage({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.actions = const [],
    required this.children,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(38, 28, 38, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: const TextStyle(
                        color: DesktopTokens.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        fontVariations: [FontVariation.weight(800)],
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: Text(
                        subtitle,
                        style: const TextStyle(
                          color: DesktopTokens.secondary,
                          fontSize: 13,
                          height: 1.7,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(width: 18),
                Row(
                  children: [
                    for (final action in actions) ...[action, const SizedBox(width: 10)],
                  ],
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1, color: DesktopTokens.hairline),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(30, 18, 30, 30),
            children: [
              for (final child in children) ...[child, const SizedBox(height: 16)],
            ],
          ),
        ),
      ],
    );
  }
}

/// One surface: the web's `surface` with its `surface-heading` (eyebrow,
/// title, optional tag and action) and a muted note under it.
class CpCard extends StatelessWidget {
  const CpCard({
    super.key,
    required this.eyebrow,
    required this.title,
    this.tag,
    this.note,
    this.action,
    this.children = const [],
  });

  final String eyebrow;
  final String title;
  final Widget? tag;
  final String? note;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontVariations: [FontVariation.weight(800)],
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (tag != null) ...[const SizedBox(width: 12), tag!],
              if (action != null) ...[const SizedBox(width: 10), action!],
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            Text(
              note!,
              style: const TextStyle(color: DesktopTokens.secondary, fontSize: 13, height: 1.65),
            ),
          ],
          for (final child in children) ...[const SizedBox(height: 14), child],
        ],
      ),
    );
  }
}

enum CpTone { neutral, accent, success, danger }

/// The web's `status-tag`: a pill with a hairline in its tone.
class CpTag extends StatelessWidget {
  const CpTag(this.text, {super.key, this.tone = CpTone.neutral});

  final String text;
  final CpTone tone;

  Color get _tone => switch (tone) {
    CpTone.neutral => DesktopTokens.secondary,
    CpTone.accent => DesktopTokens.accent,
    CpTone.success => DesktopTokens.success,
    CpTone.danger => DesktopTokens.danger,
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: tone == CpTone.accent ? DesktopTokens.accentSoft : Colors.transparent,
      border: Border.all(color: _tone.withValues(alpha: 0.55)),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: _tone,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        fontVariations: const [FontVariation.weight(700)],
      ),
    ),
  );
}

/// One column of a [CpTable]: its label and how much of the row it takes.
class CpColumn {
  const CpColumn(this.label, {this.flex = 1});
  final String label;
  final int flex;
}

/// The web's `clients-table`: a hairline header row and one hairline-separated
/// row per record, each cell sized by its column.
class CpTable extends StatelessWidget {
  const CpTable({super.key, required this.columns, required this.rows, this.subRows = const {}});

  final List<CpColumn> columns;
  final List<List<Widget>> rows;

  /// A line the web prints under one row rather than in a column: a failed
  /// backup's own message. Keyed by the row it belongs to.
  final Map<int, Widget> subRows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: DesktopTokens.sunken,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                for (final column in columns)
                  Expanded(
                    flex: column.flex,
                    child: Text(
                      column.label,
                      style: const TextStyle(
                        color: DesktopTokens.meta,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontVariations: [FontVariation.weight(700)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var index = 0; index < rows.length; index++) ...[
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: DesktopTokens.hairline)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (var cell = 0; cell < columns.length; cell++)
                    Expanded(
                      flex: columns[cell].flex,
                      child: cell < rows[index].length
                          ? rows[index][cell]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
            if (subRows[index] case final sub?)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: sub,
              ),
          ],
        ],
      ),
    );
  }
}

/// A cell's text in the table's own size.
class CpCell extends StatelessWidget {
  const CpCell(
    this.text, {
    super.key,
    this.strong = false,
    this.muted = false,
    this.tone,
    this.ltr = false,
  });

  final String text;
  final bool strong;
  final bool muted;
  final Color? tone;

  /// A value the web prints as a left-to-right run inside the Arabic layout
  /// (`3.08 MB`, `23:00:00`): without this the reader sees `MB 3.08`.
  final bool ltr;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textDirection: ltr ? TextDirection.ltr : null,
    style: TextStyle(
      color: tone ?? (muted ? DesktopTokens.meta : (strong ? DesktopTokens.ink : DesktopTokens.secondary)),
      fontSize: 13,
      fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
      fontVariations: strong ? const [FontVariation.weight(700)] : null,
    ),
  );
}

/// The web's `state-panel module-placeholder`: what a page shows instead of an
/// empty table - an eyebrow, a sentence in the h1 slot, and one line under it.
class CpEmptyState extends StatelessWidget {
  const CpEmptyState({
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
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
    decoration: BoxDecoration(
      color: DesktopTokens.sunken,
      border: Border.all(color: DesktopTokens.hairline),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    child: Column(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 22, color: DesktopTokens.meta),
          const SizedBox(height: 12),
        ],
        Text(
          eyebrow,
          style: const TextStyle(
            color: DesktopTokens.accent,
            fontSize: 12,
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
            fontSize: 18,
            fontWeight: FontWeight.w800,
            fontVariations: [FontVariation.weight(800)],
            height: 1.4,
          ),
        ),
        if (description != null) ...[
          const SizedBox(height: 8),
          Text(
            description!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: DesktopTokens.secondary, fontSize: 13, height: 1.6),
          ),
        ],
      ],
    ),
  );
}

/// A button that keeps the shell's font. `styleFrom(textStyle:)` would replace
/// the family and draw Arabic as empty boxes on Windows, so only size, padding
/// and shape are set here.
class CpButton extends StatelessWidget {
  const CpButton(
    this.label, {
    super.key,
    this.onPressed,
    this.primary = false,
    this.compact = false,
    this.icon,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool compact;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final text = base.copyWith(
      fontSize: compact ? 12 : 12.5,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation.weight(700)],
      color: danger ? DesktopTokens.danger : null,
    );
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, compact ? 32 : 38)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: compact ? 12 : 16)),
      textStyle: WidgetStatePropertyAll(text),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall)),
      ),
    );
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: danger ? DesktopTokens.danger : null),
          const SizedBox(width: 6),
        ],
        Text(label, style: text),
      ],
    );
    return primary
        ? FilledButton(style: style, onPressed: onPressed, child: child)
        : OutlinedButton(
            style: style.copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => BorderSide(
                  color: states.contains(WidgetState.disabled)
                      ? DesktopTokens.hairline
                      : (danger ? DesktopTokens.danger.withValues(alpha: 0.6) : DesktopTokens.controlEdge),
                ),
              ),
            ),
            onPressed: onPressed,
            child: child,
          );
  }
}

/// A labelled field: the web's `field` with its label above the control.
class CpField extends StatelessWidget {
  const CpField({super.key, required this.label, required this.child, this.flex = 1});

  final String label;
  final Widget child;
  final int flex;

  @override
  Widget build(BuildContext context) => Expanded(
    flex: flex,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

/// The web's `form-grid`: fields in a wrapping row.
class CpFormRow extends StatelessWidget {
  const CpFormRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var index = 0; index < children.length; index++) ...[
        if (index > 0) const SizedBox(width: 14),
        children[index],
      ],
    ],
  );
}

/// A select on the desktop's own fill and edge.
class CpSelect extends StatelessWidget {
  const CpSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.enabled = true,
  });

  final String value;
  final List<({String value, String label})> items;
  final ValueChanged<String?>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    // The family comes from the theme: a bare TextStyle would fall back to a
    // face without Arabic and draw boxes on Windows.
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final style = base.copyWith(color: DesktopTokens.ink, fontSize: 13);
    return Container(
    height: 38,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: DesktopTokens.sunken,
      border: Border.all(color: DesktopTokens.controlEdge),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: items.any((item) => item.value == value) ? value : null,
        isExpanded: true,
        dropdownColor: DesktopTokens.raised,
        iconEnabledColor: DesktopTokens.meta,
        style: style,
        hint: Text(
          items.isEmpty ? '—' : items.first.label,
          style: style.copyWith(color: DesktopTokens.meta),
        ),
        items: [
          for (final item in items)
            DropdownMenuItem<String>(
              value: item.value,
              child: Text(item.label, style: style),
            ),
        ],
        selectedItemBuilder: (context) => [
          for (final item in items)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                item.label,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
        ],
        onChanged: enabled ? onChanged : null,
      ),
    ),
  );
  }
}

/// A checkbox with its label, the web's `small-note` tick.
class CpCheck extends StatelessWidget {
  const CpCheck({super.key, required this.label, required this.value, this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onChanged == null ? null : () => onChanged!(!value),
    borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: Checkbox(
              value: value,
              onChanged: onChanged == null ? null : (next) => onChanged!(next ?? false),
              side: const BorderSide(color: DesktopTokens.controlEdge),
              activeColor: DesktopTokens.accent,
              checkColor: DesktopTokens.onAccent,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12.5, height: 1.5),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A text input on the desktop's sunken fill.
class CpInput extends StatelessWidget {
  const CpInput({
    super.key,
    required this.controller,
    this.hint,
    this.numeric = false,
    this.enabled = true,
    this.onChanged,
    this.ltr = false,
  });

  final TextEditingController controller;
  final String? hint;
  final bool numeric;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  /// A machine value (a clock, an id) that must read left to right.
  final bool ltr;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 38,
    child: TextField(
      controller: controller,
      enabled: enabled,
      textDirection: ltr ? TextDirection.ltr : null,
      textAlign: ltr ? TextAlign.left : TextAlign.start,
      onChanged: onChanged,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      style: const TextStyle(color: DesktopTokens.ink, fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: DesktopTokens.meta, fontSize: 13),
        isDense: true,
        filled: true,
        fillColor: DesktopTokens.sunken,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
          borderSide: const BorderSide(color: DesktopTokens.controlEdge),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
          borderSide: const BorderSide(color: DesktopTokens.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
          borderSide: const BorderSide(color: DesktopTokens.focus, width: 2),
        ),
      ),
    ),
  );
}

/// The one line a page shows when a read failed, in the words the web uses.
class CpNote extends StatelessWidget {
  const CpNote(this.text, {super.key, this.tone = DesktopTokens.warning});

  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: DesktopTokens.sunken,
      border: Border.all(color: tone.withValues(alpha: 0.5)),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    child: Text(text, style: TextStyle(color: tone, fontSize: 12.5, height: 1.5)),
  );
}

/// A surface with no heading: the web's bare `<section class="surface">` that
/// carries only a key/value sheet or a panel.
class CpSurface extends StatelessWidget {
  const CpSurface({super.key, required this.children, this.edge});

  final List<Widget> children;
  final Color? edge;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
    decoration: BoxDecoration(
      color: DesktopTokens.column,
      border: Border.all(color: edge ?? DesktopTokens.hairline),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

/// The web's `metric`: a label, a strong figure, and one small line under it.
class CpMetric extends StatelessWidget {
  const CpMetric({super.key, required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: DesktopTokens.ink,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              fontVariations: [FontVariation.weight(800)],
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(
              note!,
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5, height: 1.4),
            ),
          ],
        ],
      ),
    ),
  );
}

/// The web's `data-table`: a two-column key/value sheet with a hairline under
/// every row.
class CpKeyValueSheet extends StatelessWidget {
  const CpKeyValueSheet({super.key, required this.rows});

  final List<({String label, String value})> rows;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: DesktopTokens.hairline),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var index = 0; index < rows.length; index++)
          Container(
            decoration: BoxDecoration(
              border: index == 0
                  ? null
                  : const Border(top: BorderSide(color: DesktopTokens.hairline)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 190,
                  child: Text(
                    rows[index].label,
                    style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(
                  child: Text(
                    rows[index].value,
                    style: const TextStyle(color: DesktopTokens.ink, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
