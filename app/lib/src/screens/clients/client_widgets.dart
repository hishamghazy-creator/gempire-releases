// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../strings.dart';
import 'client_data.dart';
import 'client_strings.dart';

/// The pieces the two client screens are built from.
///
/// The page frame itself is the app's shared one (`FinancePageBody`,
/// `FinancePanel`, `FinanceButton`, `FinanceFormGrid`): a clients page with its
/// own heading, spacing and button shapes would be a fourth design in a program
/// that already has three. What lives here is only what the web's clients
/// screens have and no other page has - the client card, its avatar, the status
/// pill and the facts strip.

/// The web's `EntityAvatar` for a client: the first letters of the name in a
/// gold-washed disc. No image, no network, nothing to fail.
class ClientAvatar extends StatelessWidget {
  const ClientAvatar({super.key, required this.name, this.size = 40});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = _initials(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: DesktopTokens.accentSoft,
        border: Border.all(color: DesktopTokens.topEdge),
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: size * .36,
          height: 1,
          fontWeight: FontWeight.w700,
          color: DesktopTokens.accent,
          letterSpacing: 0,
        ),
      ),
    );
  }

  /// Two letters at most: the first letter of the first two words. Arabic
  /// letters have no case, so nothing is upper-cased into a different glyph.
  static String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return '؟';
    final letters = words.take(2).map((w) => String.fromCharCode(w.runes.first));
    return letters.join();
  }
}

/// A status pill. The web's `.status-tag`, with its own tones.
enum ClientChipTone { accent, warning, danger, quiet }

class ClientChip extends StatelessWidget {
  const ClientChip(this.label, {super.key, this.tone = ClientChipTone.accent});
  final String label;
  final ClientChipTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, ink) = switch (tone) {
      ClientChipTone.accent => (DesktopTokens.accentSoft, DesktopTokens.accent),
      ClientChipTone.warning => (
        const Color(0x2AEDAF61),
        DesktopTokens.warning,
      ),
      ClientChipTone.danger => (const Color(0x2AFF8E87), DesktopTokens.danger),
      ClientChipTone.quiet => (DesktopTokens.column, DesktopTokens.meta),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, height: 1.4, color: ink),
      ),
    );
  }
}

/// One label/value pair in the client header, laid out the way the web's
/// `WorkspaceFact` is: the label above the value, the value never wrapped
/// away from its label.
class ClientFact extends StatelessWidget {
  const ClientFact({
    super.key,
    required this.label,
    required this.value,
    this.valueStyle,
    this.ltr = false,
  });
  final String label;
  final String value;
  final TextStyle? valueStyle;

  /// A phone number, an email or a code is left-to-right even inside an Arabic
  /// screen. Without this the leading + of a phone number is moved to the end
  /// by the bidi algorithm, which is not a small thing to read as a phone.
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
            fontSize: 11,
            height: 1.45,
            color: DesktopTokens.meta,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          textDirection: ltr ? TextDirection.ltr : null,
          style:
              valueStyle ??
              (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
                fontSize: 14,
                height: 1.5,
                color: DesktopTokens.ink,
              ),
        ),
      ],
    );
  }
}

/// One client in the gallery: a way into the client's own page, not a database
/// row. Everything drawn here is a field the list already carries.
class ClientCard extends StatefulWidget {
  const ClientCard({
    super.key,
    required this.client,
    required this.tierName,
    required this.arabic,
    required this.onOpen,
    this.onArchiveRequest,
    this.onArchive,
    this.onDeleteRequest,
    this.onDelete,
    this.confirmingArchive = false,
    this.confirmingDelete = false,
    this.onCancelConfirm,
    this.busy = false,
    this.sinceLabel,
  });

  final ErpClient client;
  final String tierName;
  final bool arabic;
  final VoidCallback onOpen;

  /// The first press asks; it never archives on its own.
  final VoidCallback? onArchiveRequest;

  /// The confirmed press, and the only one that writes.
  final VoidCallback? onArchive, onDelete, onCancelConfirm;
  final VoidCallback? onDeleteRequest;
  final bool confirmingArchive, confirmingDelete, busy;
  final String? sinceLabel;

  @override
  State<ClientCard> createState() => _ClientCardState();
}

class _ClientCardState extends State<ClientCard> {
  bool _hover = false;

  /// The card's own language, from the shell's toggle.
  String _t(Word w) => widget.arabic ? w.ar : w.en;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = widget.client;
    final title = (theme.textTheme.titleMedium ?? const TextStyle()).copyWith(
      fontSize: 16,
      height: 1.45,
      fontWeight: FontWeight.w700,
      color: DesktopTokens.ink,
    );
    final meta = (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
      fontSize: 11,
      height: 1.45,
      color: DesktopTokens.meta,
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onOpen,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, _hover ? -1 : 0, 0),
          padding: const EdgeInsets.all(DesktopTokens.space20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
            border: Border.all(
              color: _hover ? DesktopTokens.accent : DesktopTokens.hairline,
            ),
            // The web's client card carries a 3 px inline-start edge in the
            // strong border colour; here it is the same edge in the same place,
            // in the theme's own token.
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [DesktopTokens.raised, DesktopTokens.column],
              stops: [0, .62],
            ),
            boxShadow: _hover ? const [DesktopTokens.cardLift] : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClientAvatar(name: client.name),
                  const SizedBox(width: DesktopTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          client.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: title,
                        ),
                        const SizedBox(height: 2),
                        Text(widget.tierName, style: meta),
                      ],
                    ),
                  ),
                  const SizedBox(width: DesktopTokens.space8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ClientChip(_stageLabel(client.stage, widget.arabic)),
                      if (client.isSuspended) ...[
                        const SizedBox(height: 4),
                        ClientChip(
                          _t(Cl.suspended),
                          tone: ClientChipTone.warning,
                        ),
                      ],
                      if (client.isArchived) ...[
                        const SizedBox(height: 4),
                        ClientChip(_t(Cl.archived), tone: ClientChipTone.danger),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: DesktopTokens.space12),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: DesktopTokens.space12,
                ),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: DesktopTokens.hairline),
                    bottom: BorderSide(color: DesktopTokens.hairline),
                  ),
                ),
                child: ClientFact(
                  label: _t(Cl.clientSince),
                  value: widget.sinceLabel ?? '—',
                ),
              ),
              const SizedBox(height: DesktopTokens.space12),
              Row(
                children: [
                  Text(
                    _t(Cl.openWorkspace),
                    style: meta.copyWith(
                      color: _hover ? DesktopTokens.accent : DesktopTokens.meta,
                    ),
                  ),
                  const Spacer(),
                  // The arrow points where the reader is going: left in
                  // Arabic, right in English. The icon is laid out in an LTR
                  // box because Material mirrors these two in an RTL tree,
                  // which would point it back at the title.
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Icon(
                      widget.arabic ? Icons.arrow_back : Icons.arrow_forward,
                      size: 16,
                      color: _hover ? DesktopTokens.accent : DesktopTokens.meta,
                    ),
                  ),
                ],
              ),
              if (widget.confirmingArchive || widget.confirmingDelete) ...[
                const SizedBox(height: DesktopTokens.space8),
                Wrap(
                  spacing: DesktopTokens.space8,
                  runSpacing: DesktopTokens.space8,
                  children: [
                    _SmallButton(
                      label: widget.confirmingDelete
                          ? _t(Cl.deleteYes)
                          : _t(Cl.archiveYes),
                      onPressed: widget.busy
                          ? null
                          : (widget.confirmingDelete
                                ? widget.onDelete
                                : widget.onArchive),
                    ),
                    _SmallButton(
                      label: _t(Cl.cancel),
                      onPressed: widget.busy ? null : widget.onCancelConfirm,
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: DesktopTokens.space8),
                Wrap(
                  spacing: DesktopTokens.space8,
                  runSpacing: DesktopTokens.space8,
                  children: [
                    if (!client.isArchived)
                      _SmallButton(
                        label: _t(Cl.archive),
                        onPressed: widget.busy ? null : widget.onArchiveRequest,
                      ),
                    _DeleteIconButton(
                      tooltip: _t(Cl.deleteForever),
                      onPressed: widget.busy ? null : widget.onDeleteRequest,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A compact text button on the card or in a contact row. It is a real button,
/// so a press on it never opens the client page underneath.
class ClientSmallButton extends StatelessWidget {
  const ClientSmallButton({
    super.key,
    required this.label,
    this.onPressed,
    this.danger = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: DesktopTokens.secondary,
        backgroundColor: DesktopTokens.column,
        textStyle: (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
          fontSize: 12,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
          side: const BorderSide(color: DesktopTokens.hairline),
        ),
      ),
      child: Text(label),
    );
  }
}

/// The web's delete control on a client card: one gold disc with a bin in it,
/// its meaning in the tooltip. A red sentence on every card made a destructive
/// action the loudest thing in the list.
class _DeleteIconButton extends StatelessWidget {
  const _DeleteIconButton({required this.tooltip, this.onPressed});
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: SizedBox(
      width: 34,
      height: 34,
      child: Material(
        color: DesktopTokens.accentSoft,
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
          child: const Icon(
            Icons.delete_outline,
            size: 17,
            color: DesktopTokens.accent,
          ),
        ),
      ),
    ),
  );
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: DesktopTokens.secondary,
        backgroundColor: DesktopTokens.column,
        textStyle: (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
          fontSize: 12,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
          side: const BorderSide(color: DesktopTokens.hairline),
        ),
      ),
      child: Text(label),
    );
  }
}

/// A form field for the client forms. The single-line case is the app's
/// `FinanceField`; this one adds the multi-line case the web's textareas need,
/// with the same height, radius and edge so the two sit in one grid.
class ClientTextField extends StatelessWidget {
  const ClientTextField({
    super.key,
    this.label,
    required this.controller,
    this.hint,
    this.lines = 1,
    this.enabled = true,
    this.keyboardType,
    this.ltr = false,
  });

  final String? label;
  final TextEditingController controller;
  final String? hint;
  final int lines;
  final bool enabled;
  final TextInputType? keyboardType;

  /// Left-to-right for phones, emails and codes, inside an Arabic form.
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      borderSide: const BorderSide(color: DesktopTokens.hairline),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
              fontSize: 14,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: DesktopTokens.ink,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Semantics(
          label: label ?? hint ?? '',
          textField: true,
          child: TextField(
            controller: controller,
            enabled: enabled,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 2,
            textDirection: ltr ? TextDirection.ltr : null,
            textAlign: ltr ? TextAlign.start : TextAlign.start,
            keyboardType:
                keyboardType ?? (lines == 1 ? TextInputType.text : TextInputType.multiline),
            style: (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
              fontSize: 14,
              height: 1.55,
              color: DesktopTokens.ink,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: DesktopTokens.meta,
              ),
              filled: true,
              fillColor: DesktopTokens.sunken,
              isDense: lines == 1,
              contentPadding: EdgeInsets.symmetric(
                horizontal: DesktopTokens.space12,
                vertical: lines == 1 ? 0 : DesktopTokens.space12,
              ),
              constraints: lines == 1
                  ? const BoxConstraints.tightFor(height: 49)
                  : null,
              border: outline,
              enabledBorder: outline,
              disabledBorder: outline,
              focusedBorder: outline.copyWith(
                borderSide: const BorderSide(
                  color: DesktopTokens.focus,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The stage word in the language the screen is in. The three values are the
/// web's own, and a value outside them is printed as it arrived rather than
/// mapped to a neighbour.
String _stageLabel(String stage, bool arabic) {
  String word(Word w) => arabic ? w.ar : w.en;
  return switch (stage) {
    'Prospect' => word(Cl.stageProspect),
    'Onboarding' => word(Cl.stageOnboarding),
    'Active' => word(Cl.stageActive),
    _ => stage,
  };
}

/// A date the way each language writes it: the app's own `arDate` in Arabic,
/// and the same day in English words rather than an Arabic month inside an
/// English sentence.
String clientDate(String iso, bool arabic) {
  if (iso.isEmpty) return '';
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  if (arabic) return arDate(iso);
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

/// The date and time a card shows: "عميل من 8 ديسمبر 2026، 11:37 ص" on the web.
String clientDateTime(DateTime? at, bool arabic) {
  if (at == null) return '';
  final iso = '${at.year.toString().padLeft(4, '0')}-'
      '${at.month.toString().padLeft(2, '0')}-'
      '${at.day.toString().padLeft(2, '0')}T'
      '${at.hour.toString().padLeft(2, '0')}:'
      '${at.minute.toString().padLeft(2, '0')}:00';
  final date = clientDate(iso, arabic);
  final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final minute = at.minute.toString().padLeft(2, '0');
  final meridiem = arabic
      ? (at.hour < 12 ? 'ص' : 'م')
      : (at.hour < 12 ? 'AM' : 'PM');
  return arabic
      ? '$date، $hour:$minute $meridiem'
      : '$date, $hour:$minute $meridiem';
}

/// Public for the client page's header, which shows the stage the same way.
String clientStageLabel(String stage, bool arabic) =>
    _stageLabel(stage, arabic);
