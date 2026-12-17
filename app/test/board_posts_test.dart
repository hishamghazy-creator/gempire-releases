/// The board's cards: what the mirror can say, and what only the live board can.
///
/// The point of these tests is the difference. A card with no line has no
/// attachments, no cancellation and no skipped stages - absent, not empty - and
/// a card whose post pointer is null has no column rather than the first one.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_sync/gempire_sync.dart';

PostRow _row({
  int id = 383,
  int? currentStage = 1026,
  String title = 'تست',
  int? plan = 83,
  bool purged = false,
}) => PostRow(
  postId: id,
  title: title,
  projectId: 36,
  monthlyPlanId: plan,
  status: 'In Progress',
  contentText: 'محتوى',
  currentStageId: currentStage,
  isPurged: purged,
);

Map<String, dynamic> _livePost({
  int id = 383,
  int? currentStage = 1026,
  List<Map<String, dynamic>> files = const [],
  String? cancelledAt,
  String? cancelledBy,
  String? skipped,
  bool purged = false,
}) => {
  'workflow_instance_id': id,
  'title': 'تست',
  'project_id': 36,
  'monthly_plan_id': 83,
  'status': 'In Progress',
  'content_text': 'محتوى',
  'current_stage_instance_id': currentStage,
  'files': files,
  'cancelled_at': cancelledAt,
  'cancelled_by': cancelledBy,
  'skipped_stages': skipped,
  'is_purged': purged,
};

Map<String, dynamic> _payload(List<Map<String, dynamic>> posts) => {
  'template': const [],
  'posts': posts,
  'stages': const [],
  'plans': const [],
  'stage_departments': const [],
  'is_management': true,
  'is_owner': true,
  'user_id': 1,
};

const _template = [
  StageTemplateEntry(templateStageId: 1, number: 1, name: 'كونتنت'),
  StageTemplateEntry(templateStageId: 2, number: 2, name: 'ميديا برودكشن'),
  StageTemplateEntry(templateStageId: 3, number: 3, name: 'تصميم'),
  StageTemplateEntry(templateStageId: 4, number: 4, name: 'مراجعة'),
  StageTemplateEntry(templateStageId: 5, number: 5, name: 'جاهز للنشر'),
];

void main() {
  group('from the mirror alone', () {
    test('a card has its column and none of the live-only facts', () {
      final posts = postsFromMirror([_row()]);
      expect(posts, hasLength(1));
      final post = posts.single;
      expect(post.postId, 383);
      expect(post.columnStageId, 1026);
      expect(post.content, 'محتوى');
      expect(post.monthlyPlanId, 83);
      expect(post.live, isNull, reason: 'no line, so nothing is claimed');
    });

    test('a null pointer is no column, not the first one', () {
      final post = postsFromMirror([_row(currentStage: null)]).single;
      expect(post.columnStageId, isNull);
    });

    test('a purged post is not drawn', () {
      expect(postsFromMirror([_row(purged: true)]), isEmpty);
    });
  });

  group('with the live board laid over it', () {
    test('the three live facts land on the matching post', () {
      final merged = mergeLive(
        postsFromMirror([_row()]),
        _payload([
          _livePost(
            files: [
              {
                'file_id': '0d002c4f',
                'filename': 'AL-SHORTA---P16.jpg',
                'content_type': 'image/jpeg',
                'stage_instance_id': 967,
              },
            ],
            cancelledAt: '2026-12-10T09:00:00',
            cancelledBy: '21',
            skipped: 'تصميم, ميديا برودكشن',
          ),
        ]),
        template: _template,
      );
      final live = merged.single.live!;
      expect(live.files.single.filename, 'AL-SHORTA---P16.jpg');
      expect(live.files.single.stageInstanceId, 967);
      expect(live.cancelledAt, '2026-12-10T09:00:00');
      expect(live.cancelledBy, '21');
      expect(live.skippedStageNames, ['تصميم', 'ميديا برودكشن']);
      expect(live.skippedTemplateStageIds, [3, 2]);
    });

    test('skipped names are kept even when the template does not know them', () {
      final merged = mergeLive(
        postsFromMirror([_row()]),
        _payload([_livePost(skipped: 'تصميم, مرحلة قديمة')]),
        template: _template,
      );
      final live = merged.single.live!;
      expect(live.skippedStageNames, ['تصميم', 'مرحلة قديمة']);
      expect(
        live.skippedTemplateStageIds,
        [3],
        reason: 'the unmatched name is shown, not resolved to a guess',
      );
    });

    test('a post the live read does not mention keeps an absent state', () {
      final merged = mergeLive(
        postsFromMirror([_row(id: 383), _row(id: 384, currentStage: 1030)]),
        _payload([_livePost(id: 383)]),
        template: _template,
      );
      final byId = {for (final post in merged) post.postId: post};
      expect(byId[383]!.live, isNotNull);
      expect(
        byId[384]!.live,
        isNull,
        reason: 'missing from one read is not the same as none attached',
      );
    });

    test('the live read fills a column the mirror does not have yet', () {
      final merged = mergeLive(
        postsFromMirror([_row(currentStage: null)]),
        _payload([_livePost(currentStage: 1026)]),
      );
      expect(merged.single.columnStageId, 1026);
    });

    test('the live read does not move a post the mirror already placed', () {
      final merged = mergeLive(
        postsFromMirror([_row(currentStage: 1025)]),
        _payload([_livePost(currentStage: 1026)]),
      );
      expect(
        merged.single.columnStageId,
        1025,
        reason: 'the mirror is the record; the fill only covers a gap',
      );
    });

    test('a post only the live read has is added, and a purged one is not', () {
      final merged = mergeLive(
        postsFromMirror([_row(id: 383)]),
        _payload([
          _livePost(id: 383),
          _livePost(id: 400, currentStage: 1040),
          _livePost(id: 401, purged: true),
        ]),
      );
      expect(merged.map((p) => p.postId), [400, 383]);
      expect(merged.first.columnStageId, 1040);
    });

    test('a payload with no posts list leaves the mirror alone', () {
      final mirror = postsFromMirror([_row()]);
      final merged = mergeLive(mirror, const {'template': []});
      expect(merged.single.postId, 383);
      expect(merged.single.live, isNull);
    });
  });

  group('the board is scoped, and the union cannot widen it', () {
    Map<String, dynamic> post(int id, {int? project = 36, int? plan = 83}) => {
      ..._livePost(id: id, currentStage: 1026),
      'project_id': project,
      'monthly_plan_id': plan,
    };

    test('a live post from another project does not enter a scoped board', () {
      final merged = mergeLive(
        postsFromMirror([_row()]),
        _payload([_livePost(), post(400, project: 99)]),
        projectId: 36,
      );
      expect(merged.map((p) => p.postId), [383]);
    });

    test('a mirror row from another project is held out too', () {
      final merged = mergeLive(
        postsFromMirror([
          _row(),
          PostRow(postId: 410, title: 'مشروع تاني', projectId: 99, monthlyPlanId: 83),
        ]),
        _payload(const []),
        projectId: 36,
      );
      expect(merged.map((p) => p.postId), [383]);
    });

    test('a live post in scope still enters', () {
      final merged = mergeLive(
        postsFromMirror([_row()]),
        _payload([_livePost(), post(400)]),
        projectId: 36,
      );
      expect(merged.map((p) => p.postId), [400, 383]);
    });

    test('the month scopes as well, and no scope means everything', () {
      final scoped = mergeLive(
        postsFromMirror([_row(plan: 83), _row(id: 385, plan: 84)]),
        _payload(const []),
        monthlyPlanId: 83,
      );
      expect(scoped.map((p) => p.postId), [383]);
      final all = mergeLive(postsFromMirror([_row(), _row(id: 385, plan: 84)]), _payload(const []));
      expect(all, hasLength(2));
    });
  });
}
