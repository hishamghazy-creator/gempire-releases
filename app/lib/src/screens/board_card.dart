import 'package:flutter/material.dart';

import '../board_posts.dart';

import '../strings.dart';
import 'board_data.dart';
import 'board_pipeline.dart';
import 'post_files.dart';

/// Board surface treatments sampled from the signed-in web reference. Kept
/// inside the board until the design owner lands the matching shared tokens.
abstract final class BoardPaint {
  static const background = Color(0xff080809);
  static const column = Color(0xff16171a);
  static const card = Color(0xff1f2024);
  static const border = Color(0xff363736);
  static const cardBorder = Color(0xff3d4048);
  static const gold = Color(0xffc9a961);
  static const brightGold = Color(0xffd4af37); // --accent-strong
  static const text = Color(0xfff4f4f6); // --text-primary
  static const dim = Color(0xff7f838c); // --text-muted
  static const blue = Color(0xff6e8aa8); // --info (badge)
  static const red = Color(0xffe5484d); // web .pcard-lamp-work
  static const amber = Color(0xffe5a100); // web .pcard-lamp-wait / -unassigned
  static const green = Color(0xff2e9e5b); // web .pcard-lamp-done
  /// The web's --edge-light: one light hairline on the card's top edge. This
  /// is what makes the dark card read as a raised pane instead of a hole.
  static const edgeLight = Color(0x0effffff);
  /// The web's --shadow-sm, 0 1px 2px rgba(0,0,0,.45).
  static const cardShadow = Color(0x73000000);
  /// Badge colours are the web's semantic tokens, not the lamp's brighter
  /// dots: on the web a status word is --success/--warning/--info.
  static const badgeSuccess = Color(0xff4a9b7a);
  static const badgeWarning = Color(0xffc2872f);
  static const badgeInfo = Color(0xff6e8aa8);
}

class BoardPill extends StatelessWidget {
  const BoardPill({
    super.key,
    required this.text,
    this.active = false,
    this.squared = false,
    this.highlight = false,
    this.onTap,
  });
  final String text;
  final bool active;
  final bool squared;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Measured off the signed-in web board: text pills are 32 tall and fully
    // round, the arrow keys are 30x36 rounded squares on their own surface.
    final border = BorderRadius.circular(squared ? 10 : 999);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: Material(
        color: active
            ? BoardPaint.gold
            : squared
            ? const Color(0xff050506)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: border,
          side: BorderSide(
            color: active || highlight
                ? BoardPaint.gold
                : BoardPaint.cardBorder,
          ),
        ),
        child: InkWell(
          borderRadius: border,
          onTap: onTap,
          child: Container(
            height: squared ? 36 : 32,
            width: squared ? 30 : null,
            padding: squared
                ? null
                : const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Text(
              text,
              style: TextStyle(
                fontSize: highlight ? 16 : 12,
                fontWeight: FontWeight.w700,
                color: active
                    ? BoardPaint.background
                    : highlight
                    ? BoardPaint.gold
                    : squared
                    ? BoardPaint.text
                    : BoardPaint.dim,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ProductionBoardCard extends StatefulWidget {
  const ProductionBoardCard({
    super.key,
    required this.task,
    this.details,
    this.projectLabel,
    required this.ar,
    required this.isContent,
    this.stages = const [],
    this.files = const [],
    this.fileAccess,
    this.onOpen,
    this.onAssign,
    this.onMove,
  });
  final BoardPost task;
  final BoardCardDetails? details;
  final String? projectLabel;
  final bool ar;
  final bool isContent;

  /// The post's own stage rows, in stage order: the subtask list under the
  /// card. Empty is drawn as nothing at all.
  final List<BoardPostStage> stages;

  /// The files on this card, as the live board reported them, and the account
  /// that may read them. Empty draws nothing: a card with no files says so by
  /// staying short, the way the phone app does.
  final List<PostFile> files;
  final PostFileAccess? fileAccess;
  final VoidCallback? onOpen;
  final VoidCallback? onAssign;
  final VoidCallback? onMove;

  @override
  State<ProductionBoardCard> createState() => _ProductionBoardCardState();
}

class _ProductionBoardCardState extends State<ProductionBoardCard> {
  bool _expanded = false;

  String _statusLabel() {
    final custom = widget.details?.statusLabel;
    if (custom != null) return custom;
    if (widget.details?.signal == BoardCardSignal.warning) {
      return widget.ar ? 'اتنقل ومفيش مسؤول' : 'Moved, not assigned';
    }
    if (widget.ar && widget.isContent && widget.task.status == 'In Progress') {
      return 'بيتكتب، لسه ما خلصش';
    }
    return widget.ar ? arStatus(widget.task.status) : widget.task.status ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final project = widget.details?.projectLabel ?? widget.projectLabel;
    final assigned = widget.details?.assignment;
    final month = widget.details?.monthLabel;
    final color = switch (widget.details?.signal) {
      BoardCardSignal.warning || BoardCardSignal.finished => BoardPaint.amber,
      BoardCardSignal.approved => BoardPaint.green,
      BoardCardSignal.active || null => BoardPaint.red,
    };
    // The dot is the lamp (web .pcard-lamp-*), the word is a badge
    // (web .pcard-badge-*): two palettes on purpose, because that is what the
    // browser draws.
    final statusColor = switch (widget.details?.signal) {
      BoardCardSignal.warning => BoardPaint.badgeWarning,
      BoardCardSignal.finished || BoardCardSignal.approved =>
        BoardPaint.badgeSuccess,
      BoardCardSignal.active || null => BoardPaint.badgeInfo,
    };
    final status = _statusLabel();
    final stage = assigned?.stageLabel;
    final assignmentLine = assigned == null
        ? null
        : '${widget.ar ? 'مُسند إلى' : 'Assigned to'} ${assigned.name}${stage == null || stage.isEmpty ? '' : ' · $stage'}';
    final title = task.title;

    // The web's card: --surface-raised on a hairline, 18px corners (the
    // token's --radius-md; the card used to carry its own 13), one light line
    // on the top edge and a 1px lift. Nothing sharp, nothing flat.
    return Material(
      color: BoardPaint.card,
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shadowColor: BoardPaint.cardShadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: BoardPaint.cardBorder),
      ),
      child: Container(
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: const Border(top: BorderSide(color: BoardPaint.edgeLight)),
        ),
        child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (widget.details?.signal == BoardCardSignal.warning)
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 12,
                    color: BoardPaint.brightGold,
                  )
                else
                  Container(
                    height: 12,
                    width: 12,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: .15),
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    project ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    // Web .pcard-project: --fs-label (12/13 in Arabic),
                    // 800, --accent-strong.
                    style: TextStyle(
                      fontSize: widget.ar ? 13 : 12,
                      height: widget.ar ? 1.5 : 1.35,
                      fontWeight: FontWeight.w800,
                      color: BoardPaint.brightGold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _expanded
                      ? (widget.ar ? 'طي الكارت' : 'Collapse card')
                      : (widget.ar ? 'وسّع الكارت' : 'Expand card'),
                  key: ValueKey('board-expand-${task.postId}'),
                  iconSize: 14,
                  color: BoardPaint.dim,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 25,
                    height: 24,
                  ),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(
                    _expanded ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                  ),
                ),
                IconButton(
                  tooltip: widget.ar ? 'افتح الكارت' : 'Open card',
                  key: ValueKey('board-open-${task.postId}'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 25,
                    height: 24,
                  ),
                  style: IconButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                      side: const BorderSide(color: BoardPaint.border),
                    ),
                  ),
                  onPressed: widget.onOpen,
                  icon: const Icon(
                    Icons.open_in_full,
                    size: 11,
                    color: BoardPaint.text,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 20, end: 49),
              // The title used to be re-aligned and re-directed per card by
              // guessing the script from the first letter: an English title
              // on an Arabic board jumped to the left edge while its own
              // status chip stayed on the right, and a title that started
              // with a number was guessed wrong. The web never does this --
              // the card is one right-to-left paragraph and the bidi
              // algorithm places an embedded Latin run inside it. So does
              // this card now (2026-12-19).
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  title,
                  maxLines: _expanded ? null : 1,
                  overflow: _expanded ? null : TextOverflow.ellipsis,
                  style: TextStyle(
                    // Web .pcard-title: --fs-card-title (14/15 in Arabic),
                    // 700, --lh-card-title (1.45/1.65).
                    fontSize: widget.ar ? 15 : 14,
                    height: widget.ar ? 1.65 : 1.45,
                    fontWeight: FontWeight.w700,
                    color: BoardPaint.text,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                if (status.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 1,
                    ),
                    // Web .pcard-badge: 1.5px outline, a 999px pill,
                    // --fs-label at 700.
                    decoration: BoxDecoration(
                      border: Border.all(color: statusColor, width: 1.5),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: widget.ar ? 13 : 12,
                        height: widget.ar ? 1.5 : 1.35,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
              ],
            ),
            if (assignmentLine != null)
              SizedBox(
                height: 21,
                width: double.infinity,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    assignmentLine,
                    key: ValueKey('board-assign-line-${task.postId}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    // Web .pcard-who: --fs-label, the name at 800.
                    style: TextStyle(
                      fontSize: widget.ar ? 13 : 12,
                      height: widget.ar ? 1.5 : 1.35,
                      fontWeight: FontWeight.w800,
                      color: BoardPaint.text,
                    ),
                  ),
                ),
              ),
            if (_expanded) ...[
              if (task.content?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SelectableText(
                    task.content!,
                    style: const TextStyle(color: BoardPaint.dim, fontSize: 12),
                  ),
                ),
              if (month != null && month.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Tooltip(
                    message: month,
                    child: Text(
                      month,
                      key: ValueKey('board-card-month-${task.postId}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: BoardPaint.gold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              BoardStageRows(
                rows: widget.stages,
                ar: widget.ar,
                postId: task.postId,
              ),
              if (widget.files.isNotEmpty && widget.fileAccess != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: PostFilesStrip(
                    files: widget.files,
                    access: widget.fileAccess!,
                    ar: widget.ar,
                    title: widget.ar ? 'ملفات الشغل' : 'Work files',
                  ),
                ),
              if (widget.onAssign != null || widget.onMove != null)
                Wrap(
                  spacing: 4,
                  children: [
                    if (widget.onAssign != null)
                      TextButton(
                        key: ValueKey('board-assign-${task.postId}'),
                        onPressed: widget.onAssign,
                        child: Text(widget.ar ? 'إسناد' : 'Assign'),
                      ),
                    if (widget.onMove != null)
                      TextButton(
                        key: ValueKey('board-move-${task.postId}'),
                        onPressed: widget.onMove,
                        child: Text(widget.ar ? 'نقل' : 'Move'),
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
