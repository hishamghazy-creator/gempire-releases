/// The board's cards, built from the sync mirror and filled by the live board.
///
/// A card on this board is a **post**, not a task. A post is one workflow
/// instance: it has a column, a title, a body, and a life that ends when it is
/// published. A task is one person's piece of work inside one of the post's
/// stages, and the two are not interchangeable - drawing tasks as cards put
/// every stage's work on the board as if each were a separate post.
///
/// Two sources, and the difference is kept rather than smoothed over:
///
///  * **The mirror** carries the post itself: its id, project, plan month,
///    title, body, status and column. It is on this PC, so it answers with no
///    line, and it is the only source of the cards.
///  * **The live board** carries three things the sync feed does not: the
///    attachments on the post, who cancelled it and when, and which stages it
///    skipped. Those are merged onto the mirror's rows by post id when there is
///    a line, and they are **absent** when there is not - [BoardPost.live] is
///    null, and the page says nothing rather than "none", because an empty list
///    of files is a claim the mirror cannot make.
///
/// The column comes from the post's own `current_stage_instance_id`, which the
/// sync feed sends. It is never inferred from the stage rows: that was tried
/// against 18 live posts and the best rule was wrong on one, which is exactly
/// the kind of fallback that hides a bug. A post whose pointer is null has no
/// column, and null is drawn as no column rather than as the first one.
library;

import 'package:gempire_sync/gempire_sync.dart';

/// A file attached to a post, from the live board.
class PostFile {
  const PostFile({
    required this.fileId,
    required this.filename,
    this.contentType,
    this.stageInstanceId,
  });

  final String fileId;
  final String filename;
  final String? contentType;

  /// The stage the file was uploaded at, when the server says.
  final int? stageInstanceId;

  static PostFile? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = '${raw['file_id'] ?? ''}';
    if (id.isEmpty) return null;
    final stage = raw['stage_instance_id'];
    return PostFile(
      fileId: id,
      filename: '${raw['filename'] ?? ''}',
      contentType: raw['content_type'] is String ? raw['content_type'] as String : null,
      stageInstanceId: stage is int ? stage : int.tryParse('$stage'),
    );
  }
}

/// What only the live board knows about one post.
class PostLive {
  const PostLive({
    this.files = const [],
    this.cancelledAt,
    this.cancelledBy,
    this.skippedStageNames = const [],
    this.skippedTemplateStageIds = const [],
    this.brief = '',
    this.links = const [],
  });

  final List<PostFile> files;
  final String? cancelledAt;

  /// The person's id as the server sent it. Resolving it to a name is the
  /// page's business, not this one's.
  final String? cancelledBy;

  /// The names exactly as the server sent them, split on commas. Names, not
  /// ids: that is what `skipped_stages` carries. A name that matches no
  /// template row is kept here rather than dropped, so a renamed column shows
  /// up as an unmatched name instead of disappearing from the board.
  final List<String> skippedStageNames;

  /// The subset of [skippedStageNames] that matched a template row, as
  /// `template_stage_id`s. Shorter than the names list when a name did not
  /// match, never padded with a guess.
  final List<int> skippedTemplateStageIds;

  /// The post's brief, `expected_output` on the wire. The web's wide card
  /// writes this field under the label البريف (observed on the live save at
  /// 1.3.148: PATCH /api/workflows/{id} carries `expected_output`), so the
  /// name here is the wire's, not a second idea of what a brief is.
  final String brief;

  /// `content_links`, the post's links as the board read sends them. Each
  /// entry is kept as its address; the payload's own shape is an array that
  /// was empty on every live post read, so an entry that is an object is read
  /// by its `url`/`label` keys and anything else is kept as text rather than
  /// dropped.
  final List<String> links;
}

/// One card on the board.
class BoardPost {
  const BoardPost({
    required this.postId,
    required this.title,
    this.columnStageId,
    this.content,
    this.status,
    this.projectId,
    this.monthlyPlanId,
    this.plannedDate,
    this.live,
  });

  /// `workflow_instance_id`.
  final int postId;
  final String title;

  /// The post's column, as a `stage_instance_id`. Null means no column.
  final int? columnStageId;
  final String? content;
  final String? status;
  final int? projectId;
  final int? monthlyPlanId;

  /// `planned_date`, the post's planned publish day, as the server sends it
  /// (`yyyy-mm-dd`). The mirror carries it, so the card can show ميعاد النشر
  /// المخطط with no line at all; the live board sends the same field and the
  /// merge prefers the mirror's copy when it has one.
  final String? plannedDate;

  /// The three live-only facts, or null when there is no line. Null is a
  /// state the page draws; an empty [PostLive] would be a claim.
  final PostLive? live;

  BoardPost copyWith({
    int? columnStageId,
    String? plannedDate,
    PostLive? live,
  }) => BoardPost(
    postId: postId,
    title: title,
    columnStageId: columnStageId ?? this.columnStageId,
    content: content,
    status: status,
    projectId: projectId,
    monthlyPlanId: monthlyPlanId,
    plannedDate: plannedDate ?? this.plannedDate,
    live: live ?? this.live,
  );

  static BoardPost fromRow(PostRow row) => BoardPost(
    postId: row.postId,
    title: row.title,
    columnStageId: row.currentStageId,
    content: row.contentText,
    status: row.status,
    projectId: row.projectId,
    monthlyPlanId: row.monthlyPlanId,
    plannedDate: row.plannedDate,
  );
}

/// The cards as the mirror has them, in the order the board draws them.
List<BoardPost> postsFromMirror(List<PostRow> rows) => [
  for (final row in rows)
    if (!row.isPurged) BoardPost.fromRow(row),
];

/// The mirror's cards with the live board laid over them, by post id.
///
/// * A post in both gets its three live facts, and its column from the live
///   read when the mirror's copy does not have one yet.
/// * A post the live read has and the mirror does not is added: it is the
///   server's own row, and hiding it would show a board the server does not
///   agree with.
/// * A post the mirror has and the live read does not keeps [BoardPost.live]
///   null. It is still drawn: the mirror is the authority for what exists, and
///   a post missing from one live read is not a post that stopped existing.
/// * A purged post is not drawn, from either side.
/// * When [projectId] or [monthlyPlanId] is given, the result is held to that
///   scope. This is a **view filter, not a permission check**: the permission is
///   the server's, and every row here arrived in a response the server filtered
///   for this person - the mirror by `entity_type` and the sweep that blanks
///   what the server stops returning, the live payload by its own per-caller
///   scoping. But a board that shows one project must not be widened by a union,
///   and a row that exists in the mirror for another project is not a card on
///   this one.
List<BoardPost> mergeLive(
  List<BoardPost> mirror,
  Map<String, dynamic> payload, {
  List<StageTemplateEntry> template = const [],
  int? projectId,
  int? monthlyPlanId,
}) {
  final rawPosts = payload['posts'];
  if (rawPosts is! List) return mirror;

  final live = <int, Map>{};
  for (final raw in rawPosts) {
    if (raw is! Map) continue;
    final id = _int(raw['workflow_instance_id']);
    if (id == null) continue;
    if (raw['is_purged'] == true) continue;
    live[id] = raw;
  }

  final byName = <String, int>{
    for (final entry in template)
      if (entry.name.trim().isNotEmpty) entry.name.trim(): entry.templateStageId,
  };

  final merged = <BoardPost>[];
  final seen = <int>{};
  for (final post in mirror) {
    final raw = live[post.postId];
    seen.add(post.postId);
    if (raw == null) {
      merged.add(post);
      continue;
    }
    merged.add(
      post.copyWith(
        columnStageId: post.columnStageId ?? _int(raw['current_stage_instance_id']),
        plannedDate: _text(raw['planned_date']),
        live: _liveFor(raw, byName),
      ),
    );
  }

  for (final entry in live.entries) {
    if (seen.contains(entry.key)) continue;
    final raw = entry.value;
    merged.add(
      BoardPost(
        postId: entry.key,
        title: '${raw['title'] ?? ''}',
        columnStageId: _int(raw['current_stage_instance_id']),
        content: raw['content_text'] is String ? raw['content_text'] as String : null,
        status: raw['status'] is String ? raw['status'] as String : null,
        projectId: _int(raw['project_id']),
        monthlyPlanId: _int(raw['monthly_plan_id']),
        plannedDate: _text(raw['planned_date']),
        live: _liveFor(raw, byName),
      ),
    );
  }

  final scoped = merged.where((post) {
    if (projectId != null && post.projectId != projectId) return false;
    if (monthlyPlanId != null && post.monthlyPlanId != monthlyPlanId) return false;
    return true;
  }).toList();
  scoped.sort((a, b) => b.postId.compareTo(a.postId));
  return scoped;
}

PostLive _liveFor(Map raw, Map<String, int> byName) {
  final files = <PostFile>[];
  final rawFiles = raw['files'];
  if (rawFiles is List) {
    for (final file in rawFiles) {
      final parsed = PostFile.fromJson(file);
      if (parsed != null) files.add(parsed);
    }
  }

  final names = <String>[];
  final rawSkipped = raw['skipped_stages'];
  if (rawSkipped is String) {
    for (final part in rawSkipped.split(',')) {
      final name = part.trim();
      if (name.isNotEmpty) names.add(name);
    }
  }

  return PostLive(
    files: files,
    cancelledAt: raw['cancelled_at'] is String ? raw['cancelled_at'] as String : null,
    cancelledBy: raw['cancelled_by'] == null ? null : '${raw['cancelled_by']}',
    skippedStageNames: names,
    skippedTemplateStageIds: [
      for (final name in names)
        if (byName[name] != null) byName[name]!,
    ],
    brief: _text(raw['expected_output']) ?? '',
    links: _links(raw['content_links']),
  );
}

/// `content_links`, kept as addresses. An object entry is read by its `url`,
/// falling back to `label`; a bare string is its own address.
List<String> _links(Object? raw) {
  if (raw is! List) return const [];
  final out = <String>[];
  for (final entry in raw) {
    if (entry is String && entry.trim().isNotEmpty) {
      out.add(entry.trim());
    } else if (entry is Map) {
      final url = '${entry['url'] ?? entry['href'] ?? ''}'.trim();
      final label = '${entry['label'] ?? entry['title'] ?? ''}'.trim();
      if (url.isNotEmpty) {
        out.add(url);
      } else if (label.isNotEmpty) {
        out.add(label);
      }
    }
  }
  return out;
}

String? _text(Object? value) {
  if (value is String) return value.isEmpty ? null : value;
  return null;
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
