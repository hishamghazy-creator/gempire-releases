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
  Future<void> drop(BoardPost snapshot, BoardDropTarget target) async =>
      throw UnsupportedError('No verified board drop');
  BoardCardDetails? details(int postId);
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

  /// Whether this gateway can create a monthly plan. The web offers
  /// "+ إنشاء خطة شهرية" from the months tree; the desktop only draws that
  /// button when the gateway behind it can actually do it, so the board never
  /// shows a control that answers with nothing.
  bool get canCreatePlan => false;
  Future<void> createPlan(int year, int month) async =>
      throw UnsupportedError('No monthly plan creation');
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
