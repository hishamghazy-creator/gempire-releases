import 'package:flutter/material.dart';

import '../board_posts.dart';
import '../strings.dart';
import 'board_data.dart';
import 'board_stage_panel.dart';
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
  static const secondary = Color(0xff8a8d93); // --text-secondary
  static const overlay = Color(0xff2a2b30); // --surface-overlay
  static const sunken = Color(0xff050506); // --surface-sunken
  static const onGold = Color(0xff14110a); // --accent-text-on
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
    this.columnLabel,
    this.onSave,
    this.onFinishPost,
    this.onFinishStage,
    this.onSendToReview,
    this.onReturnToWork,
    this.onDelete,
    this.onAttachFile,
    this.onAddLink,
    this.queued = false,
    this.deleteReason,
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

  /// The column the card stands in, named the way its header names it. The
  /// web draws it as a chip in the card's meta, beside the status badge.
  final String? columnLabel;

  /// The card's own verbs. A null one is a control the card does not draw:
  /// the gateway decides, because it is the side that knows the template and
  /// the permissions.
  final VoidCallback? onSave;
  final VoidCallback? onFinishPost;
  final VoidCallback? onFinishStage;
  final VoidCallback? onSendToReview;
  final VoidCallback? onReturnToWork;
  final VoidCallback? onDelete;

  /// The stage panel's "أرفق ملف" and "ضيف رابط", which belong to one stage
  /// row rather than to the card.
  final ValueChanged<BoardPostStage>? onAttachFile;
  final void Function(BoardPostStage row, String link)? onAddLink;

  /// A write on this card that is still waiting for a line. Drawn as a small
  /// chip so the person can see their own change is kept; a queued move to a
  /// stage row the server has not created yet changes no field on the card, so
  /// without this the only trace of it would be the app bar's count, and a
  /// change nobody can see is the one that gets made twice.
  final bool queued;

  /// Why the card draws no Delete button right now, in the person's own
  /// language, when there is something worth saying. Null draws nothing.
  ///
  /// A button that is simply absent is a dead control by another name: the
  /// person cannot tell whether they may not delete this card or whether the
  /// program is offline. This is the sentence that tells them.
  final String? deleteReason;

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
    final column = widget.columnLabel?.trim() ?? '';
    final planned = _plannedLabel();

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
                BoardLamp(
                  key: ValueKey('board-lamp-${task.postId}'),
                  signal: widget.details?.signal,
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
                if (widget.queued) ...[
                  const SizedBox(width: 6),
                  _QueuedChip(ar: widget.ar),
                ],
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
                  tooltip: widget.ar ? 'افتح الكارت عريض' : 'Open the card wide',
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
                // The stage chip in the card's meta: the web's second
                // .pcard-meta row, one chip naming the column the card
                // stands in.
                if (column.isNotEmpty)
                  BoardChip(
                    key: ValueKey('board-card-stage-${task.postId}'),
                    text: column,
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
            if (_expanded) _body(context, task, month: month, planned: planned),
          ],
        ),
        ),
      ),
    );
  }

  /// The planned publish day, as the card prints it: the web's own date line
  /// (`📅 ميعاد النشر المخطط: 2026-12-28`), in the reader's calendar.
  String? _plannedLabel() {
    final raw = widget.task.plannedDate?.trim();
    if (raw == null || raw.isEmpty) return null;
    return widget.ar ? arDate(raw) : raw;
  }

  /// The opened card's body, drawn as the web draws it: the caption under its
  /// own label, the month and the planned publish day, the brief when there is
  /// one, then one panel per stage the post actually carries, then the card's
  /// own buttons.
  Widget _body(
    BuildContext context,
    BoardPost task, {
    required String? month,
    required String? planned,
  }) {
    final ar = widget.ar;
    final stageIds = {
      for (final row in widget.stages) row.stageInstanceId,
    };
    // A file whose stage has no panel on this card still belongs on the card:
    // an attachment the server placed on a stage the board does not draw must
    // not vanish because its row is missing.
    final looseFiles = [
      for (final file in widget.files)
        if (file.stageInstanceId == null ||
            !stageIds.contains(file.stageInstanceId))
          file,
    ];
    final content = task.content?.trim() ?? '';
    final brief = task.live?.brief.trim() ?? '';
    final actions = <Widget>[
      if (widget.onSave != null)
        BoardActionButton(
          buttonKey: ValueKey('board-save-${task.postId}'),
          label: ar ? BoardAr.save : BoardEn.save,
          primary: true,
          onPressed: widget.onSave,
        ),
      if (widget.onFinishPost != null)
        BoardActionButton(
          buttonKey: ValueKey('board-finish-post-${task.postId}'),
          label: ar ? BoardAr.postFinished : BoardEn.postFinished,
          onPressed: widget.onFinishPost,
        ),
      if (widget.onFinishStage != null)
        BoardActionButton(
          buttonKey: ValueKey('board-finish-stage-${task.postId}'),
          label: ar ? BoardAr.stageFinished : BoardEn.stageFinished,
          onPressed: widget.onFinishStage,
        ),
      if (widget.onSendToReview != null)
        BoardActionButton(
          buttonKey: ValueKey('board-send-review-${task.postId}'),
          label: ar ? BoardAr.sendToReview : BoardEn.sendToReview,
          onPressed: widget.onSendToReview,
        ),
      if (widget.onAssign != null)
        BoardActionButton(
          buttonKey: ValueKey('board-assign-${task.postId}'),
          label: ar ? BoardAr.assign : BoardEn.assign,
          onPressed: widget.onAssign,
        ),
      if (widget.onMove != null)
        BoardActionButton(
          buttonKey: ValueKey('board-move-${task.postId}'),
          label: ar ? BoardAr.move : BoardEn.move,
          onPressed: widget.onMove,
        ),
      if (widget.onReturnToWork != null)
        BoardActionButton(
          buttonKey: ValueKey('board-return-${task.postId}'),
          label: ar ? BoardAr.returnToWork : BoardEn.returnToWork,
          onPressed: widget.onReturnToWork,
        ),
      if (widget.onDelete != null)
        BoardActionButton(
          buttonKey: ValueKey('board-delete-${task.postId}'),
          label: ar ? BoardAr.delete : BoardEn.delete,
          danger: true,
          onPressed: widget.onDelete,
        )
      else if (widget.deleteReason != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 4),
          child: Row(
            children: [
              const Icon(Icons.cloud_off_outlined, size: 14, color: BoardPaint.badgeWarning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.deleteReason!,
                  key: ValueKey('board-delete-reason-${task.postId}'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: BoardPaint.badgeWarning,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1, color: BoardPaint.border),
          const SizedBox(height: 8),
          Text(
            ar ? BoardAr.content : BoardEn.content,
            style: TextStyle(
              fontSize: ar ? 13 : 12,
              height: ar ? 1.5 : 1.35,
              fontWeight: FontWeight.w800,
              color: BoardPaint.dim,
            ),
          ),
          if (content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SelectableText(
                content,
                key: ValueKey('board-card-content-${task.postId}'),
                style: TextStyle(
                  fontSize: ar ? 15 : 14,
                  height: ar ? 1.7 : 1.55,
                  color: BoardPaint.text,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                ar ? BoardAr.noTextYet : BoardEn.noTextYet,
                key: ValueKey('board-card-empty-${task.postId}'),
                style: TextStyle(
                  fontSize: ar ? 13 : 12,
                  height: ar ? 1.5 : 1.35,
                  color: BoardPaint.dim,
                ),
              ),
            ),
          if (month != null && month.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 12,
                    color: BoardPaint.dim,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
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
                ],
              ),
            ),
          if (planned != null)
            BoardCardLine(
              key: ValueKey('board-card-planned-${task.postId}'),
              icon: Icons.event_outlined,
              ar: ar,
              text: '${ar ? BoardAr.plannedLine : BoardEn.plannedLine}: $planned',
            ),
          if (brief.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                ar ? BoardAr.brief : BoardEn.brief,
                style: TextStyle(
                  fontSize: ar ? 13 : 12,
                  height: ar ? 1.5 : 1.35,
                  fontWeight: FontWeight.w800,
                  color: BoardPaint.dim,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SelectableText(
                brief,
                key: ValueKey('board-card-brief-${task.postId}'),
                style: TextStyle(
                  fontSize: ar ? 13 : 12,
                  height: ar ? 1.6 : 1.45,
                  color: BoardPaint.secondary,
                ),
              ),
            ),
          ],
          if (widget.isContent && widget.onOpen != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: BoardActionButton(
                  buttonKey: ValueKey('board-write-wide-${task.postId}'),
                  glyph: '⤢',
                  label: ar ? BoardAr.writeWide : BoardEn.writeWide,
                  onPressed: widget.onOpen,
                ),
              ),
            ),
          for (final row in widget.stages)
            BoardStagePanel(
              row: row,
              ar: ar,
              postId: task.postId,
              files: [
                for (final file in widget.files)
                  if (file.stageInstanceId == row.stageInstanceId) file,
              ],
              fileAccess: widget.fileAccess,
              // Adding work belongs to the stage the card stands on, as it
              // does on the web: a stage that is finished is a record, not an
              // inbox.
              onAttach:
                  widget.onAttachFile == null ||
                      row.stageInstanceId != task.columnStageId
                  ? null
                  : () => widget.onAttachFile!(row),
              onAddLink:
                  widget.onAddLink == null ||
                      row.stageInstanceId != task.columnStageId
                  ? null
                  : (link) => widget.onAddLink!(row, link),
            ),
          if (looseFiles.isNotEmpty && widget.fileAccess != null) ...[
            const SizedBox(height: 8),
            Text(
              ar ? BoardAr.attachments : BoardEn.attachments,
              style: TextStyle(
                fontSize: ar ? 13 : 12,
                fontWeight: FontWeight.w800,
                color: BoardPaint.dim,
              ),
            ),
            const SizedBox(height: 6),
            PostFilesStrip(
              files: looseFiles,
              access: widget.fileAccess!,
              ar: ar,
            ),
          ],
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 6, runSpacing: 6, children: actions),
            ),
        ],
      ),
    );
  }
}

/// The card's status lamp, drawn the way the web draws it.
///
/// app.css `.pcard-lamp-*`: a 12px circle, a green tick when every stage is
/// done, an amber warning mark when a stage moved without a name, a pulsing
/// amber dot while a stage waits for review, a pulsing red dot while somebody
/// is working, and an empty ring when nothing is known. The pulse is the web's
/// own 1.8s ease-in-out - scale to 1.3 with a 4px halo and 75% opacity at the
/// midpoint - and it stops when the platform asks for reduced motion.
/// The mark for a write that is kept on this PC and not yet sent.
class _QueuedChip extends StatelessWidget {
  const _QueuedChip({required this.ar});

  final bool ar;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('board-queued-chip'),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: BoardPaint.badgeWarning.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: BoardPaint.badgeWarning.withValues(alpha: 0.5)),
        ),
        child: Text(
          ar ? 'في الانتظار' : 'Waiting',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: BoardPaint.badgeWarning,
          ),
        ),
      );
}

class BoardLamp extends StatefulWidget {
  const BoardLamp({super.key, required this.signal});
  final BoardCardSignal? signal;

  @override
  State<BoardLamp> createState() => _BoardLampState();
}

class _BoardLampState extends State<BoardLamp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  bool get _pulses =>
      widget.signal == BoardCardSignal.active ||
      widget.signal == BoardCardSignal.finished;

  void _sync() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_pulses && !reduce) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else if (_pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant BoardLamp oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final signal = widget.signal;
    if (signal == BoardCardSignal.approved) {
      return const _LampMark('\u2713', BoardPaint.green);
    }
    if (signal == BoardCardSignal.warning) {
      return const _LampMark('!', BoardPaint.amber);
    }
    if (signal == null) {
      return SizedBox(
        width: 12,
        height: 12,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: BoardPaint.cardBorder),
          ),
        ),
      );
    }
    final colour = signal == BoardCardSignal.finished
        ? BoardPaint.amber
        : BoardPaint.red;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_pulse.value);
        return SizedBox(
          width: 12,
          height: 12,
          child: Transform.scale(
            scale: 1 + .3 * t,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colour.withValues(alpha: 1 - .25 * t),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colour.withValues(alpha: .2 * t),
                    spreadRadius: 4 * t,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A glyph inside the 12px lamp box, clipped the way the web clips it so the
/// mark never runs into the first letters of the title (the web fixed exactly
/// that on Dec 17 2026).
class _LampMark extends StatelessWidget {
  const _LampMark(this.glyph, this.colour);
  final String glyph;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 12,
      height: 12,
      child: ClipOval(
        child: Center(
          child: Text(
            glyph,
            style: TextStyle(
              fontSize: 11,
              height: 1,
              fontWeight: FontWeight.w900,
              color: colour,
            ),
          ),
        ),
      ),
    );
  }
}
