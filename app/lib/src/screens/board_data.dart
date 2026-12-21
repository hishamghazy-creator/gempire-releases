import 'package:flutter/foundation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../board_posts.dart';

enum BoardViewState { ready, loading, forbidden, offline, unavailable }

/// Project- and account-scoped data. Implemented by the mirror/sync owner, not
/// by the page. Projects are limited to the signed-in person's authorized
/// scope. Cards, card details, and stages are limited to the selected project
/// and applicable plan. Permissions, destinations, and assignees come from
/// the authorized source; do not widen access or infer a department roster.
/// The page does not substitute a status edit for a stage mutation. Each
/// mutating method must enforce permission again.
abstract class BoardData extends ChangeNotifier {
  BoardViewState get viewState => BoardViewState.ready;
  List<BoardProject> get projects;
  BoardProject? get activeProject;
  void selectProject(int projectId);
  List<BoardMonth> get months;
  BoardMonth? get activeMonth;
  void selectMonth(String monthId);
  List<BoardStage> get stages;
  List<BoardPost> get cards;

  /// Missing unless the server can verify both this source and this exact
  /// target atomically. The gesture alone does not authorize an operation.
  BoardDropTarget? dragTarget(BoardPost post) => null;

  /// Whether a drag of [post] may land on [target]. The default keeps the older
  /// single-target contract: a gateway that names one destination accepts only
  /// that one. A gateway that knows the whole set overrides this, so a drag and
  /// the Move picker answer from the same rule.
  bool acceptsDrop(BoardPost post, BoardDropTarget target) =>
      dragTarget(post) == target;
  Future<void> drop(BoardPost snapshot, BoardDropTarget target) async =>
      throw UnsupportedError('No verified board drop');
  BoardCardDetails? details(int postId);

  /// The stage rows this post actually carries, in stage order, with the
  /// status each one holds. This is the card's subtask list: the phone draws
  /// one row per stage (`v2_board_screen.dart`, "مراحل الكارت") and the web
  /// draws the same rows inside the opened card. The board itself does not
  /// derive them from the columns: a post that skipped a stage has no row for
  /// it, and a row that exists but is not the card's column still belongs on
  /// the card.
  ///
  /// Empty means the mirror has no stage rows for this post, which is drawn as
  /// nothing rather than as "no stages".
  List<BoardPostStage> stagesOf(int postId) => const [];
  bool canCreate(int stageId);
  bool canAssign(int postId);
  bool canMove(int postId);
  Future<List<BoardDestination>> assignmentStages(int postId);
  Future<List<BoardPerson>> departmentPeople(int postId, int stageId);

  /// Return the confirmed assignment, or throw. This must not move the card
  /// or replace the current stage's executor. Refresh [details] from the same
  /// source of truth before returning.
  Future<BoardAssignment> assign(int postId, int stageId, int personId);
  Future<List<BoardDestination>> moveStages(int postId);

  /// Use the server's Move rules, including review/stage exceptions. Return
  /// after the new position is reflected in the mirror, or throw.
  Future<void> move(int postId, int stageId);
  Future<void> createContent(int stageId, String title);

  /// Whether this card carries a write that is saved here and still waiting
  /// for a line. False for a gateway with no queue behind it.
  bool hasQueuedWrite(int postId) => false;

  /// Whether this gateway can create a monthly plan. The web offers
  /// "+ إنشاء خطة شهرية" from the months tree; the desktop only draws that
  /// button when the gateway behind it can actually do it, so the board never
  /// shows a control that answers with nothing.
  bool get canCreatePlan => false;
  Future<void> createPlan(int year, int month) async =>
      throw UnsupportedError('No monthly plan creation');

  // ---------------------------------------------------------------------
  // The card's own verbs (2026-12-19)
  //
  // The web's card offers Save, Post finished, Stage finished, Send to
  // review, Return to work and Delete, and each one is a different write on a
  // different stage. They are asked for one at a time, and the answer decides
  // whether the card draws the control at all: a button that answers with
  // nothing is worse than a button that is not there.
  //
  // The gateway owns the rules, because it holds the template: which stage is
  // Content, which one may send straight to Review, which one has no work of
  // its own. The card does not name a stage to guess a verb.
  // ---------------------------------------------------------------------

  /// Save writes the post's own fields: title, caption, planned date, brief
  /// and links. It does not move the card.
  bool canSavePost(int postId) => false;
  Future<void> savePost(int postId, BoardPostDraft draft) async =>
      throw UnsupportedError('No post save');

  /// "البوست خلص": the post's own writing is finished. Saves what is on the
  /// card, then hands the content stage in.
  bool canFinishPost(int postId) => false;
  Future<void> finishPost(int postId, BoardPostDraft draft) async =>
      throw UnsupportedError('No post finish');

  /// "المرحلة خلصت": the stage the card stands on is handed in.
  bool canFinishStage(int postId) => false;
  Future<void> finishStage(int postId) async =>
      throw UnsupportedError('No stage finish');

  /// "ابعت للمراجعة": a media stage that is done goes to management without
  /// design, so this is a move to Review that approves the current stage.
  bool canSendToReview(int postId) => false;
  Future<void> sendToReview(int postId) async =>
      throw UnsupportedError('No review move');

  /// "رجّع للتنفيذ": step back one stage, to the previous one only.
  bool canReturnToWork(int postId) => false;
  Future<void> returnToWork(int postId) async =>
      throw UnsupportedError('No return to work');

  /// "حذف": removed for good, keeping the log.
  bool canDeletePost(int postId) => false;
  Future<void> deletePost(int postId) async =>
      throw UnsupportedError('No post delete');

  /// The stage panel's "أرفق ملف". False while this build has no upload path:
  /// the web posts the bytes and then attaches them to the stage row.
  bool canAttachFile(int postId) => false;

  /// Upload the picked files to the stage row the card stands on. Implemented
  /// by the gateway that owns the upload; the board never invents the route.
  Future<void> attachFile(int postId, BoardPostStage row) async =>
      throw UnsupportedError('No stage upload');

  /// The stage panel's "ضيف رابط". The link lands in the post's `content_links`
  /// with the rest of them, which is where the web keeps it.
  bool canAddLink(int postId) => false;
}

class BoardProject {
  const BoardProject(this.id, this.name);
  final int id;
  final String name;
}

class BoardMonth {
  const BoardMonth(
    this.id,
    this.label, {
    this.year,
    this.month,
    this.postCount,
  });
  final String id;
  final String label;

  /// The plan's calendar period, when the gateway knows it. The months tree
  /// uses it to place the plan under its year and month; without it the label
  /// is read instead.
  final int? year;
  final int? month;

  /// How many posts the plan holds, when the gateway can say.
  final int? postCount;
}

// BoardPublishStep lives in the engine (gempire_sync/nav_rail.dart), not here:
// the web, the phone and the PC all need the same three roles, and two copies
// of an enum is how two surfaces end up disagreeing about what lifts. This file
// keeps using the name; it comes through the gempire_sync import above.

class BoardStage {
  const BoardStage({
    required this.id,
    required this.label,
    this.isContent = false,
    this.publishStep,
    this.stageInstanceIds = const {},
  });
  final int id;
  final String label;
  final bool isContent;
  final BoardPublishStep? publishStep;
  final Set<int> stageInstanceIds;
}

enum BoardDropKind { stage, publish }

typedef BoardDropTarget = ({BoardDropKind kind, int? stageId});

class BoardDestination {
  const BoardDestination(this.id, this.label, {this.peopleCount});
  final int id;
  final String label;
  final int? peopleCount;
}

class BoardPerson {
  const BoardPerson(this.id, this.name);
  final int id;
  final String name;
}

/// The post's own fields, as the web's wide card edits them. The names are the
/// wire's: `content_text`, `planned_date`, `expected_output` and
/// `content_links` are the four keys the live wide-card save sends.
class BoardPostDraft {
  const BoardPostDraft({
    required this.title,
    required this.content,
    this.plannedDate,
    this.brief = '',
    this.links = const [],
  });

  final String title;
  final String content;

  /// `planned_date`, `yyyy-mm-dd`, or null when the post has none.
  final String? plannedDate;

  /// `expected_output`, the field the web's البريف writes.
  final String brief;

  /// `content_links`, in order.
  final List<String> links;
}

class BoardAssignment {
  const BoardAssignment(this.name, {this.stageLabel});
  final String name;
  final String? stageLabel;
}

enum BoardCardSignal { active, warning, finished, approved }

class BoardCardDetails {
  const BoardCardDetails({
    this.projectLabel,
    this.statusLabel,
    this.monthLabel,
    this.assignment,
    this.signal,
  });
  final String? projectLabel;
  final String? statusLabel;

  /// Display label for this card's own plan month, supplied by the mirror.
  /// No fallback to the filter, due date, or stage if the card has no month.
  final String? monthLabel;
  final BoardAssignment? assignment;
  final BoardCardSignal? signal;
}


/// One stage row of one post: the subtask under a card.
///
/// The status words and the three marks are the phone's, not invented here:
/// `_doneStage` is {Completed, Approved, Cancelled} and `_waitingStatuses` is
/// {Submitted, In Review, Pending Review, Pending Approval}
/// (`gempire-mobile`, lib/features/v2/v2_board_screen.dart). Reading one field
/// only would move a live stage into the wrong mark, so both the row's
/// `stage_status` and its `status` are honoured, exactly as the phone does.
class BoardPostStage {
  const BoardPostStage({
    required this.stageInstanceId,
    required this.number,
    required this.name,
    this.status,
    this.stageStatus,
    this.performerName,
  });

  final int stageInstanceId;

  /// `stage_number`, the row's own order inside its post.
  final int number;
  final String name;

  /// The row's `status` as the feed sends it.
  final String? status;

  /// The row's `stage_status`, when the feed sends it as well.
  final String? stageStatus;

  /// The person working this stage, when the source can name them. The mirror
  /// carries no employee directory, so this is null there and the row simply
  /// says the stage and its state instead of guessing a name.
  final String? performerName;

  static const _done = {'Completed', 'Approved', 'Cancelled'};
  static const _waiting = {
    'Submitted',
    'In Review',
    'Pending Review',
    'Pending Approval',
  };

  /// Finished: every status field the row carries has to agree.
  bool get done =>
      (stageStatus != null && _done.contains(stageStatus)) ||
      (status != null && _done.contains(status));

  /// Handed in and waiting for a decision.
  bool get waiting =>
      !done &&
      ((stageStatus != null && _waiting.contains(stageStatus)) ||
          (status != null && _waiting.contains(status)));

  /// The one word the row ends with, in the reader's language.
  ///
  /// The Arabic is the web's own table, verbatim: "Stage finished" is
  /// المرحلة خلصت and "Stage finished, waiting for review" is
  /// المرحلة خلصت، مستنية المراجعة (audit of 19 December 2026, read out of the
  /// shipped web assembly at 1.3.148). The in-progress word is left as it is
  /// on purpose: the table carries three keys for that idea - Running =
  /// شغالة, In progress = قيد التنفيذ, Working on it = شغال عليه - and which of
  /// them a stage's own state uses is a question for the owner, not a
  /// substitution to guess.
  /// The stage panel's chip, in the web's four words plus the one it uses for
  /// a stage somebody is working on (2026-12-19, read off the live board):
  /// "✓ خلص", "جديد", "مستني الاعتماد", "محتاج تعديل". The table's "Working on
  /// it" = شغال عليه is the word for a row that is actually being worked, and
  /// an unknown state reads as جديد rather than as a fifth word.
  String chipWord(bool ar) {
    final value = (stageStatus ?? status ?? '').trim();
    if (done) return ar ? '✓ خلص' : '✓ Done';
    if (const {
      'Modification Required',
      'Returned',
      'Rejected',
      'Needs Changes',
    }.contains(value)) {
      return ar ? 'محتاج تعديل' : 'Needs changes';
    }
    if (waiting) return ar ? 'مستني الاعتماد' : 'Waiting for approval';
    if (value == 'In Progress') return ar ? 'شغال عليه' : 'Working on it';
    return ar ? 'جديد' : 'New';
  }

  String stateWord(bool ar) => done
      ? (ar ? 'المرحلة خلصت' : 'Done')
      : waiting
      ? (ar ? 'المرحلة خلصت، مستنية المراجعة' : 'Waiting for review')
      : (ar ? 'شغالة' : 'In progress');
}
