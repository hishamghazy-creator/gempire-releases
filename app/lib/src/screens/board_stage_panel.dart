/// The pieces the expanded card is built from, taken from the web's own card
/// (`.pcard-sub`, `.pcard-chip`, `.pcard-label`, `.pcard-line`,
/// `.primary-button`, `.secondary-button`) as the signed-in board draws them.
///
/// The numbers are the browser's: a stage panel is the overlay surface
/// (#2a2b30) on a hairline, 10px corners, 8px of padding; a chip is a 999px
/// pill in the same overlay with the muted ink; a label is 13px at 800 in
/// --text-muted; a line is 13px in --text-secondary. The desktop draws the
/// same card at the same sizes, in Cairo for Arabic, so a screenshot of the
/// two is the same card.
library;

import 'package:flutter/material.dart';

import '../strings.dart';
import '../board_posts.dart';
import '../design/desktop_tokens.dart';
import 'board_data.dart';
import 'post_files.dart';

/// One line of the card body: a leading glyph and one sentence.
class BoardCardLine extends StatelessWidget {
  const BoardCardLine({
    super.key,
    required this.text,
    this.icon,
    this.ar = true,
    this.gold = false,
  });

  final String text;
  final IconData? icon;
  final bool ar;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 13, color: DesktopTokens.meta),
            ),
            const SizedBox(width: 5),
          ],
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: ar ? 13 : 12,
                height: ar ? 1.5 : 1.35,
                color: gold ? DesktopTokens.accent : DesktopTokens.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The stage panel's state chip: `✓ خلص`, `جديد`, `مستني الاعتماد`,
/// `محتاج تعديل`.
class BoardChip extends StatelessWidget {
  const BoardChip({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: DesktopTokens.overlay,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: DesktopTokens.hairline),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: ar ? 13 : 12,
          height: ar ? 1.5 : 1.35,
          color: DesktopTokens.secondary,
        ),
      ),
    );
  }
}

/// The web's two buttons: the gold `primary-button` and the sunken
/// `secondary-button` on a hairline. One place, so the card's controls cannot
/// drift apart.
class BoardActionButton extends StatelessWidget {
  const BoardActionButton({
    super.key,
    required this.label,
    this.onPressed,
    this.primary = false,
    this.danger = false,
    this.compact = true,
    this.glyph,
    this.icon,
    this.buttonKey,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final bool compact;
  final String? glyph;
  final IconData? icon;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    final ink = primary
        ? DesktopTokens.onAccent
        : danger
        ? DesktopTokens.lampWork
        : DesktopTokens.ink;
    return Material(
      color: primary ? DesktopTokens.accent : DesktopTokens.sunken,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: primary
              ? DesktopTokens.accent
              : danger
              ? DesktopTokens.lampWork
              : DesktopTokens.hairline,
        ),
      ),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(10),
        onTap: onPressed,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 20,
            vertical: compact ? 8 : 12,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: ink),
                const SizedBox(width: 6),
              ] else if (glyph != null) ...[
                Text(
                  glyph!,
                  style: TextStyle(fontSize: 12, height: 1, color: ink),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? (ar ? 13 : 12) : (ar ? 15 : 14),
                  height: ar ? 1.5 : 1.35,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One stage of the card: the stage, its state chip, the person on it, its
/// own previews, and — on the stage the card stands on — the two ways to add
/// work to it.
///
/// The web draws this per stage (`_stageSection` in the board page): the rows
/// are not one flat list of the card's stages, they are the card's own
/// workflow, each with the state it is in and the work attached to it. Files
/// belong to the stage they were uploaded at, which is why the panel filters
/// them by `stage_instance_id` instead of showing one strip for the card.
class BoardStagePanel extends StatefulWidget {
  const BoardStagePanel({
    super.key,
    required this.row,
    required this.ar,
    required this.postId,
    this.files = const [],
    this.fileAccess,
    this.onAttach,
    this.onAddLink,
  });

  final BoardPostStage row;
  final bool ar;
  final int postId;

  /// The files uploaded at this stage, and the account that may read them.
  final List<PostFile> files;
  final PostFileAccess? fileAccess;
  final VoidCallback? onAttach;
  final ValueChanged<String>? onAddLink;

  @override
  State<BoardStagePanel> createState() => _BoardStagePanelState();
}

class _BoardStagePanelState extends State<BoardStagePanel> {
  final _link = TextEditingController();

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final ar = widget.ar;
    return Container(
      key: ValueKey(
        'board-stage-row-${row.stageInstanceId}-${widget.postId}',
      ),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: DesktopTokens.overlay,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DesktopTokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: ar ? 14 : 13,
                    height: ar ? 1.5 : 1.35,
                    fontWeight: FontWeight.w700,
                    color: DesktopTokens.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              BoardChip(text: row.chipWord(ar)),
            ],
          ),
          if (row.performerName case final who?)
            BoardCardLine(text: who, ar: ar, icon: Icons.person_outline),
          if (widget.files.isNotEmpty && widget.fileAccess != null) ...[
            const SizedBox(height: 6),
            Text(
              ar ? BoardAr.stagePreview : BoardEn.stagePreview,
              style: TextStyle(
                fontSize: ar ? 13 : 12,
                height: ar ? 1.5 : 1.35,
                fontWeight: FontWeight.w800,
                color: DesktopTokens.meta,
              ),
            ),
            const SizedBox(height: 6),
            PostFilesStrip(
              files: widget.files,
              access: widget.fileAccess!,
              ar: ar,
            ),
          ],
          if (widget.onAttach != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: BoardActionButton(
                label: ar ? BoardAr.attachFile : BoardEn.attachFile,
                onPressed: widget.onAttach,
                buttonKey: ValueKey(
                  'board-stage-attach-${row.stageInstanceId}-${widget.postId}',
                ),
              ),
            ),
          ],
          if (widget.onAddLink != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 34,
                    child: TextField(
                      controller: _link,
                      style: TextStyle(
                        fontSize: ar ? 14 : 13,
                        color: DesktopTokens.ink,
                      ),
                      // Web `.pcard-edit`: --surface-overlay on a
                      // --border-strong hairline, an 8px corner and 6/8 of
                      // padding. The near-black fill it had read as a hole
                      // punched in the stage panel.
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: ar
                            ? BoardAr.addLinkHint
                            : BoardEn.addLinkHint,
                        hintStyle: const TextStyle(
                          fontSize: 12.5,
                          color: DesktopTokens.meta,
                        ),
                        filled: true,
                        fillColor: DesktopTokens.overlay,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: DesktopTokens.cardEdge,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: DesktopTokens.cardEdge,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: DesktopTokens.accent,
                          ),
                        ),
                      ),
                      onSubmitted: (value) {
                        final text = value.trim();
                        if (text.isEmpty) return;
                        widget.onAddLink!(text);
                        _link.clear();
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                BoardActionButton(
                  label: ar ? BoardAr.add : BoardEn.add,
                  onPressed: () {
                    final text = _link.text.trim();
                    if (text.isEmpty) return;
                    widget.onAddLink!(text);
                    _link.clear();
                  },
                  buttonKey: ValueKey(
                    'board-stage-link-${row.stageInstanceId}-${widget.postId}',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
