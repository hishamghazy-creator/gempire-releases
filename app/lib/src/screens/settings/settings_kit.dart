/// The frames and small parts the settings cards are built from: the card, its
/// heading, its tag, a field, a fact row and the two button sizes.
///
/// Deliberately the same values the rest of the desktop uses - the card fill,
/// hairline and radius from `DesktopTokens`, the gold accent for eyebrows and
/// primary actions, the 12/13/18/22 type sizes - so a person moving from the
/// board to settings does not land in a second product.
library;

import 'package:flutter/material.dart';

import '../../design/desktop_surface.dart';
import '../../design/desktop_tokens.dart';

/// The card: a raised panel with a hairline edge and the web's own order -
/// eyebrow, title, one muted line, then the controls.
class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    required this.eyebrow,
    required this.title,
    this.tag,
    this.action,
    this.children = const [],
    this.trailingBody,
  });

  final String eyebrow;
  final String title;

  /// The small pill the web puts at the top-left of a card: قراءة فقط, مميّز,
  /// تم الحفظ محليًا, قائمة الانتظار المشتركة.
  final String? tag;
  final Widget? action;
  final List<Widget> children;

  /// A body line that sits under the heading but before the controls, as the
  /// web's muted paragraphs do.
  final Widget? trailingBody;

  @override
  Widget build(BuildContext context) {
    // The web's card surface, drawn by the one widget that owns it: raised
    // fill, a lit rim, the top highlight and the 1px lift. DesktopSurface was
    // written for exactly this and had no callers.
    return SizedBox(
      width: double.infinity,
      child: DesktopSurface(
        tier: DesktopSurfaceTier.card,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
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
                    Text(eyebrow, style: _eyebrowStyle),
                    const SizedBox(height: 4),
                    Text(title, style: _titleStyle),
                  ],
                ),
              ),
              if (tag != null) ...[const SizedBox(width: 12), SettingsTag(tag!)],
              if (action != null) ...[const SizedBox(width: 10), action!],
            ],
          ),
          if (trailingBody != null) ...[const SizedBox(height: 10), trailingBody!],
          for (final child in children) ...[const SizedBox(height: 14), child],
        ],
        ),
      ),
    );
  }
}

const _eyebrowStyle = TextStyle(
  color: DesktopTokens.accent,
  fontSize: 12,
  fontWeight: FontWeight.w700,
  fontVariations: [FontVariation.weight(700)],
);

const _titleStyle = TextStyle(
  color: DesktopTokens.ink,
  fontSize: 18,
  fontWeight: FontWeight.w800,
  fontVariations: [FontVariation.weight(800)],
  height: 1.4,
);

/// The muted paragraph every card carries under its heading.
class SettingsBody extends StatelessWidget {
  const SettingsBody(this.text, {super.key, this.tone = DesktopTokens.secondary});

  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(color: tone, fontSize: 13, height: 1.65),
  );
}

/// The pill beside a card title. Gold on the accent wash, exactly like the
/// web's status-tag.
class SettingsTag extends StatelessWidget {
  const SettingsTag(this.text, {super.key, this.tone = DesktopTokens.accent});

  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: DesktopTokens.accentSoft,
      border: Border.all(color: tone.withValues(alpha: 0.55)),
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: tone,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        fontVariations: const [FontVariation.weight(700)],
      ),
    ),
  );
}

/// A button that keeps the shell's font. `styleFrom(textStyle:)` replaces the
/// whole text style, family included, and an Arabic label then draws as empty
/// boxes on Windows - so the family comes from the theme and only size and
/// padding change here.
class SettingsButton extends StatelessWidget {
  const SettingsButton(
    this.label, {
    super.key,
    this.onPressed,
    this.primary = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final text = base.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation.weight(700)],
    );
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(expand ? double.infinity : 0, 38)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
      textStyle: WidgetStatePropertyAll(text),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall)),
      ),
    );
    final child = Text(label, style: text);
    return primary
        ? FilledButton(style: style, onPressed: onPressed, child: child)
        : OutlinedButton(
            style: style.copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => BorderSide(
                  color: states.contains(WidgetState.disabled)
                      ? DesktopTokens.hairline
                      : DesktopTokens.controlEdge,
                ),
              ),
            ),
            onPressed: onPressed,
            child: child,
          );
  }
}

/// A labelled field: the muted label the web puts above the input, then the
/// input itself, on the same sunken fill as the rest of the desktop.
class SettingsField extends StatelessWidget {
  const SettingsField({
    super.key,
    required this.label,
    required this.controller,
    this.obscure = false,
    this.hint,
    this.enabled = true,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure;
  final String? hint;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      borderSide: const BorderSide(color: DesktopTokens.hairline),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: DesktopTokens.meta,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontVariations: [FontVariation.weight(600)],
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: TextField(
            controller: controller,
            obscureText: obscure,
            // The bundled Arabic face has no bullet (U+2022), so the default
            // mask drew as a row of empty boxes. An asterisk is in both faces
            // and reads as a mask.
            obscuringCharacter: '*',
            enabled: enabled,
            onSubmitted: onSubmitted,
            style: const TextStyle(color: DesktopTokens.ink, fontSize: 13.5),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: DesktopTokens.sunken,
              hintText: hint,
              hintStyle: const TextStyle(color: DesktopTokens.meta, fontSize: 13),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: outline,
              enabledBorder: outline,
              focusedBorder: outline.copyWith(
                borderSide: const BorderSide(color: DesktopTokens.accent),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One read-only fact: the muted label at the start of the line (the right, in
/// Arabic) and the value beside it.
class SettingsFact extends StatelessWidget {
  const SettingsFact({super.key, required this.label, required this.value, this.labelWidth = 130});

  final String label;
  final String value;
  final double labelWidth;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: labelWidth,
        child: Text(label, style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5)),
      ),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(
            color: DesktopTokens.ink,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            fontVariations: [FontVariation.weight(700)],
          ),
        ),
      ),
    ],
  );
}

/// A checkbox with its label on the same line, the way both accessibility rows
/// read on the web.
class SettingsCheck extends StatelessWidget {
  const SettingsCheck({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
    onTap: onChanged == null ? null : () => onChanged!(!value),
    child: Row(
    children: [
      SizedBox(
        width: 28,
        height: 28,
        child: Checkbox(
          value: value,
          onChanged: onChanged == null ? null : (next) => onChanged!(next ?? false),
          side: const BorderSide(color: DesktopTokens.controlEdge),
          activeColor: DesktopTokens.accent,
          checkColor: DesktopTokens.onAccent,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: onChanged == null ? DesktopTokens.meta : DesktopTokens.ink,
            fontSize: 13,
          ),
        ),
      ),
    ],
    ),
  );
}

/// The web's date and time for a row: `19 ديسمبر 2026، 8:47 م`, digits first and
/// a 12-hour clock, wrapped in a left-to-right isolate so the day, the year and
/// the meridiem stay in the order an Arabic reader expects.
String settingsWhen(DateTime? value) {
  if (value == null) return '—';
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final minute = value.minute.toString().padLeft(2, '0');
  final meridiem = value.hour < 12 ? 'ص' : 'م';
  return '\u2066${value.day} ${months[value.month - 1]} ${value.year}، $hour:$minute $meridiem\u2069';
}
