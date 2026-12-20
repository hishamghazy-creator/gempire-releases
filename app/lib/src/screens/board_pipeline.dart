/// The stage circles of one post inside the monthly plan, and the stage rows
/// under a card. Both are the phone's language, carried to the PC unchanged:
///
///  * **The circles** are `_MonthsColumn._planPost` in `gempire-mobile`
///    (lib/features/v2/v2_board_screen.dart): a 28px circle per template
///    stage, joined by 3px segments, a finished stage filled and ticked, the
///    stage the post stands on ringed in gold with a soft glow, and the ones
///    still ahead left as an outline. The label under each circle is the
///    stage's short name, because a 28px column cannot hold
///    "ميديا برودكشن" — the full name stays in the card's stage rows and in
///    the pill beside the title.
///  * **The rows** are `_stageSection` in the same file: one row per stage
///    row the post carries, in stage order, with a coloured mark and one
///    word — خلصت / مستنية المراجعة / شغالة. Files and previews belong to the
///    stage row too, and they are not drawn here.

library;

import 'package:flutter/material.dart';

import '../design/desktop_tokens.dart';
import 'board_data.dart';

/// The short name a circle's label uses. Same pairs the phone shortens, so the
/// two surfaces name a stage the same way.
String shortStageName(String name, bool ar) {
  final n = name.trim();
  if (n == 'ميديا برودكشن') return 'ميديا';
  if (n == 'جاهز للنشر' || n == 'محطة النشر') return 'نشر';
  const en = {
    'media production': 'Media',
    'ready to publish': 'Publish',
    'publishing station': 'Publish',
    'content': 'Content',
  };
  final hit = en[n.toLowerCase()];
  if (hit != null) return hit;
  return n;
}

/// One row of stage circles for a post in the monthly plan.
///
/// [currentIndex] is the index in [stages] of the stage the post stands on, and
/// `stages.length` means the post is published: every circle is finished. A
/// negative index means the card has no column, which draws every circle as
/// still ahead rather than pretending it is on the first one.
class BoardPipelineRow extends StatelessWidget {
  const BoardPipelineRow({
    super.key,
    required this.stages,
    required this.currentIndex,
    required this.ar,
    this.postId,
  });

  final List<String> stages;
  final int currentIndex;
  final bool ar;
  final int? postId;

  static const _gold = Color(0xffd4af37);

  @override
  Widget build(BuildContext context) {
    if (stages.isEmpty) return const SizedBox.shrink();
    final published = currentIndex >= stages.length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < stages.length; i++)
          Expanded(
            child: _step(
              i,
              done: published || i < currentIndex,
              now: !published && i == currentIndex,
              last: i == stages.length - 1,
              label: shortStageName(stages[i], ar),
            ),
          ),
      ],
    );
  }

  Widget _step(
    int index, {
    required bool done,
    required bool now,
    required bool last,
    required String label,
  }) {
    final reached = done || now;
    final line = const SizedBox(height: 3);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: index == 0
                      ? Colors.transparent
                      : (index <= currentIndex || done
                            ? _gold
                            : DesktopTokens.hairline),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Container(
              key: ValueKey('plan-step-$index${postId == null ? '' : '-$postId'}'),
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? _gold : DesktopTokens.column,
                border: Border.all(
                  color: now
                      ? _gold
                      : (done ? _gold : DesktopTokens.cardEdge),
                  width: now ? 2.6 : 2,
                ),
                boxShadow: now
                    ? const [
                        BoxShadow(color: Color(0x4DD4AF37), spreadRadius: 4),
                        BoxShadow(
                          color: Color(0x99D4AF37),
                          blurRadius: 16,
                        ),
                      ]
                    : null,
              ),
              child: done
                  ? const Icon(
                      Icons.check,
                      size: 16,
                      color: DesktopTokens.canvas,
                    )
                  : Text(
                      '${index + 1}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: now ? _gold : DesktopTokens.meta,
                      ),
                    ),
            ),
            Expanded(child: Container(
              height: 3,
              decoration: BoxDecoration(
                color: last
                    ? Colors.transparent
                    : (index < currentIndex ? _gold : DesktopTokens.hairline),
                borderRadius: BorderRadius.circular(2),
              ),
            )),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: now ? FontWeight.w900 : FontWeight.w600,
            color: reached ? _gold : DesktopTokens.meta,
          ),
        ),
        line,
      ],
    );
  }
}

/// The card's stages, under the card: one row per stage row the post carries.
///
/// The phone opens each row onto its work, its files and its buttons. On the
/// PC the files and the previews are another section's job, so this list is
/// the row itself — the stage, its mark and its word — and nothing that would
/// have to be faked when there is no line.
class BoardStageRows extends StatelessWidget {
  const BoardStageRows({
    super.key,
    required this.rows,
    required this.ar,
    this.postId,
  });

  final List<BoardPostStage> rows;
  final bool ar;
  final int? postId;

  static const _green = Color(0xff2e9e5b);
  static const _amber = Color(0xffe0a200);

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ar ? 'مراحل الكارت' : "The card's stages",
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: DesktopTokens.meta,
            ),
          ),
          const SizedBox(height: 6),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                key: ValueKey(
                  'board-stage-row-${row.stageInstanceId}'
                  '${postId == null ? '' : '-$postId'}',
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(9, 8, 9, 8),
                decoration: BoxDecoration(
                  // Glass on the card rather than a hole in it: a faint lift
                  // of the card's own surface, edged with a hairline, so the
                  // row reads as a pane laid on the card and not as a gap.
                  color: Colors.white.withValues(alpha: .045),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: DesktopTokens.cardEdge.withValues(alpha: .55),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      row.done ? Icons.check_circle : Icons.circle,
                      size: 12,
                      color: row.done
                          ? _green
                          : (row.waiting ? _amber : DesktopTokens.meta),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        row.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: DesktopTokens.ink,
                        ),
                      ),
                    ),
                    if (row.performerName case final who?)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: Text(
                          who,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: DesktopTokens.meta,
                          ),
                        ),
                      ),
                    Text(
                      row.stateWord(ar),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: row.done
                            ? _green
                            : (row.waiting ? _amber : DesktopTokens.meta),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
