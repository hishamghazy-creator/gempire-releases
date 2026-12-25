import 'package:flutter/material.dart';

import '../board_posts.dart';
import '../design/desktop_tokens.dart';
import '../strings.dart';
import 'board_data.dart';
import 'board_stage_panel.dart';
import 'post_files.dart';
import '../i18n/loc.dart';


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
            ? DesktopTokens.accent
            : squared
            ? DesktopTokens.sunken
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: border,
          side: BorderSide(
            color: active || highlight
                ? DesktopTokens.accent
                : DesktopTokens.cardEdge,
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
                    ? DesktopTokens.canvas
                    : highlight
                    ? DesktopTokens.accent
                    : squared
                    ? DesktopTokens.ink
                    : DesktopTokens.meta,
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
      return webAr('Moved, not assigned', arabic: widget.ar);
    }
    if (widget.ar && widget.isContent && widget.task.status == 'In Progress') {
      return 'بيتكتب، لسه ما خلصش';
    }
    return widget.ar ? arStatus(widget.task.status) : widget.task.status ?? '';
  }

  /// The web's `.pcard-who`: one sentence, three weights. The words
  /// "مُسند إلى" and the `·` stay at --text-secondary, the name is 800 in
  /// --text-primary and the stage 700 in --text-secondary, exactly as the
  /// browser splits them into `.pcard-who-name` and `.pcard-who-stage`.
  Widget _who(BoardAssignment assigned, String? stage) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: widget.ar ? 'مُسند إلى ' : 'Assigned to '),
        TextSpan(
          text: assigned.name,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: DesktopTokens.ink,
          ),
        ),
        if (stage != null && stage.isNotEmpty)
          TextSpan(
            text: ' · $stage',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: DesktopTokens.secondary,
            ),
          ),
      ],
    ),
    key: ValueKey('board-assign-line-${widget.task.postId}'),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    // Web .pcard-who: --fs-label, --text-secondary.
    style: TextStyle(
      fontSize: widget.ar ? 13 : 12,
      height: widget.ar ? 1.5 : 1.35,
      color: DesktopTokens.secondary,
    ),
  );

  /// The card names its own font family instead of inheriting one.
  ///
  /// Every other surface in the program sets its family from DesktopTokens;
  /// this card set none of its sixteen styles, so it drew in whatever the
  /// ambient theme happened to resolve to. On a build whose theme carried no
  /// family, that is the card with no Arabic face at all - and the card is the
  /// surface that was photographed showing broken Arabic. Naming it here is a
  /// no-op where the theme already resolved to the same family, and the end of
  /// an inherited dependency where it did not.
  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: TextStyle(
      fontFamily: widget.ar ? DesktopTokens.arabicFamily : DesktopTokens.cardLatinFamily,
      fontFamilyFallback: DesktopTokens.familyFallback,
    ),
    child: _card(context),
  );

  Widget _card(BuildContext context) {
    final task = widget.task;
    final project = widget.details?.projectLabel ?? widget.projectLabel;
    final assigned = widget.details?.assignment;
    final month = widget.details?.monthLabel;
    // The dot is the lamp (web .pcard-lamp-*), the word is a badge
    // (web .pcard-badge-*): two palettes on purpose, because that is what the
    // browser draws.
    final statusColor = switch (widget.details?.signal) {
      BoardCardSignal.warning => DesktopTokens.warning,
      BoardCardSignal.finished || BoardCardSignal.approved =>
        DesktopTokens.success,
      BoardCardSignal.active || null => DesktopTokens.info,
    };
    final status = _statusLabel();
    final stage = assigned?.stageLabel;
    final title = task.title;
    final column = widget.columnLabel?.trim() ?? '';
    final planned = _plannedLabel();

    // The web's board card: --surface-raised on a --border-strong rim, 12px
    // corners (`.pcard`'s own radius, narrower than the 18px card token the
    // other pages use), one light line on the top edge and the --shadow-sm
    // lift. The corners were 18px, which is the radius of a card on a page,
    // not of a card in a column.
    return Container(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        boxShadow: [DesktopTokens.cardLift],
      ),
      child: Material(
        color: DesktopTokens.raised,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: DesktopTokens.cardEdge),
        ),
        child: Container(
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: const Border(top: BorderSide(color: DesktopTokens.topEdge)),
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
                      color: DesktopTokens.accentStrong,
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
                  color: DesktopTokens.meta,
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
                  tooltip: webAr('Open the card wide', arabic: widget.ar),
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
                      side: const BorderSide(color: DesktopTokens.hairline),
                    ),
                  ),
                  onPressed: widget.onOpen,
                  icon: const Icon(
                    Icons.open_in_full,
                    size: 11,
                    color: DesktopTokens.ink,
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
                  // Web `.pcard-title`: two lines while the card is shut,
                  // three once it is open (`.pcard-title.open`).
                  maxLines: _expanded ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    // Web .pcard-title: --fs-card-title (14/15 in Arabic),
                    // 700, --lh-card-title (1.45/1.65).
                    fontSize: widget.ar ? 15 : 14,
                    height: widget.ar ? 1.65 : 1.45,
                    fontWeight: FontWeight.w700,
                    color: DesktopTokens.ink,
                  ),
                ),
              ),
            ),
            // The web's first `.pcard-meta` row: the state badge and the
            // person, side by side. `.pcard-meta` is one flex row with a 6px
            // gap, so a narrow column wraps the person under the badge.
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
                if (assigned != null) _who(assigned, stage),
              ],
            ),
            // The web's second `.pcard-meta` row: one chip naming the column
            // the card stands in, on its own line under the badge.
            if (column.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    BoardChip(
                      key: ValueKey('board-card-stage-${task.postId}'),
                      text: column,
                    ),
                  ],
                ),
              ),
            if (_expanded) _body(context, task, month: month, planned: planned),
          ],
        ),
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
              const Icon(Icons.cloud_off_outlined, size: 14, color: DesktopTokens.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.deleteReason!,
                  key: ValueKey('board-delete-reason-${task.postId}'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: DesktopTokens.warning,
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
          const Divider(height: 1, color: DesktopTokens.hairline),
          const SizedBox(height: 8),
          // Web: the label and `.pcard-text.pcard-excerpt` are drawn only
          // when the post has a caption, and the caption is clamped to two
          // lines. A card with no caption starts at its month line.
          if (content.isNotEmpty) ...[
            Text(
              ar ? BoardAr.content : BoardEn.content,
              style: TextStyle(
                fontSize: ar ? 13 : 12,
                height: ar ? 1.5 : 1.35,
                fontWeight: FontWeight.w800,
                color: DesktopTokens.meta,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SelectableText(
                content,
                key: ValueKey('board-card-content-${task.postId}'),
                maxLines: 2,
                style: TextStyle(
                  fontSize: ar ? 15 : 14,
                  height: ar ? 1.7 : 1.55,
                  color: DesktopTokens.ink,
                ),
              ),
            ),
          ],
          if (month != null && month.trim().isNotEmpty)
            // Web: `.pcard-line` — the month at --fs-label in
            // --text-secondary, 4 above it. The web prefixes it with the 🗓
            // emoji; the desktop draws the calendar glyph instead, because a
            // Windows build with no emoji fallback would draw a tofu box.
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Tooltip(
                message: month,
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: DesktopTokens.secondary,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        month,
                        key: ValueKey('board-card-month-${task.postId}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: ar ? 13 : 12,
                          height: ar ? 1.5 : 1.35,
                          color: DesktopTokens.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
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
                  color: DesktopTokens.meta,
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
                  color: DesktopTokens.secondary,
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
                  // The web prefixes this button with ⤢; the desktop draws the
                  // same mark as the card's open control does, because the
                  // arrow glyph has no fallback here and rendered as a box.
                  icon: Icons.open_in_full,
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
                color: DesktopTokens.meta,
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
          color: DesktopTokens.warning.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: DesktopTokens.warning.withValues(alpha: 0.5)),
        ),
        child: Text(
          webAr('Waiting', arabic: ar),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: DesktopTokens.warning,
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
      return const _LampMark('\u2713', DesktopTokens.lampDone);
    }
    if (signal == BoardCardSignal.warning) {
      return const _LampMark('!', DesktopTokens.lampWait);
    }
    if (signal == null) {
      return SizedBox(
        width: 12,
        height: 12,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: DesktopTokens.cardEdge),
          ),
        ),
      );
    }
    final colour = signal == BoardCardSignal.finished
        ? DesktopTokens.lampWait
        : DesktopTokens.lampWork;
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
