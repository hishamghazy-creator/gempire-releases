/// A post: one row of the `workflow` entity in the sync mirror.
///
/// The board's cards are posts, not tasks. A task is one person's piece of work
/// inside a post's stage; the post is the thing the board draws, with a column
/// of its own and a life that ends when it is published. The mirror has carried
/// these rows since the sync feed existed, untyped, and this is the type.
///
/// The field list is the server's, read from a live `/sync/changes` item:
/// `workflow_instance_id, project_id, monthly_plan_id, title, status, post_type,
/// planned_date, objective, expected_output, content_text, content_links,
/// started_at, completed_at, is_purged, current_stage_instance_id`.
///
/// Two of those carry a rule worth stating here:
///
///  * [currentStageId] is the post's column, and it is the server's own answer.
///    **Null means no column**, not the first column: a card with no stages yet,
///    or a purged one, has no place on the board and must not be drawn in one.
///    The desktop used to guess a column from the stage rows; that guess was
///    wrong on 13 of 18 live posts, and a fallback that is right most of the
///    time is a bug with a lid on it. There is no derivation, only this field.
///  * Three things the board draws are not in the feed at all: attachments, who
///    cancelled a post and when, and which stages were skipped. They come from
///    the live board read and are absent when there is no line. Absent is the
///    state; a blank that looks like "none" would be a claim the mirror cannot
///    make.
library;

/// One post, as the mirror holds it.
class PostRow {
  PostRow({
    required this.postId,
    required this.title,
    this.projectId,
    this.monthlyPlanId,
    this.status,
    this.postType,
    this.plannedDate,
    this.contentText,
    this.currentStageId,
    this.isPurged = false,
  });

  /// `workflow_instance_id`.
  final int postId;
  final String title;
  final int? projectId;
  final int? monthlyPlanId;

  /// The post's own status, which is not a column: `Draft`, `In Progress`,
  /// `Completed`, `Cancelled`.
  final String? status;
  final String? postType;
  final String? plannedDate;
  final String? contentText;

  /// `current_stage_instance_id`, the post's column. Null means no column.
  final int? currentStageId;

  /// A purged post is one the server withheld or the owner removed. It is
  /// never drawn.
  final bool isPurged;

  /// Builds a post from an entity row's `data`, or null when the row cannot be
  /// a post at all - no id, or no id we can read. Tolerant of a number sent as
  /// a string, because the feed has done both.
  static PostRow? fromEntity(Map<String, dynamic> data) {
    final id = _int(data['workflow_instance_id']) ?? _int(data['id']);
    if (id == null) return null;
    final title = data['title'];
    return PostRow(
      postId: id,
      title: title is String ? title : '',
      projectId: _int(data['project_id']),
      monthlyPlanId: _int(data['monthly_plan_id']),
      status: _string(data['status']),
      postType: _string(data['post_type']),
      plannedDate: _string(data['planned_date']),
      contentText: _string(data['content_text']),
      currentStageId: _int(data['current_stage_instance_id']),
      isPurged: data['is_purged'] == true || data['is_purged'] == 1,
    );
  }

  static int? _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static String? _string(Object? value) {
    if (value is String) return value.isEmpty ? null : value;
    if (value is num) return '$value';
    return null;
  }
}
