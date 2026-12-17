/// The post model, against the field list a live /sync/changes item carries.
///
/// Two of these tests exist because the board got them wrong before: a post
/// with no current stage must have no column (not the first one), and a post
/// that is purged must not be drawn at all.
library;

import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:test/test.dart';

import 'support/sqlite_libs.dart';

Map<String, dynamic> _workflow({
  int id = 383,
  int? currentStage = 1026,
  String status = 'In Progress',
  bool purged = false,
  Map<String, dynamic> extra = const {},
}) => {
  'workflow_instance_id': id,
  'project_id': 36,
  'monthly_plan_id': 83,
  'title': 'تست',
  'status': status,
  'post_type': 'post',
  'planned_date': '2026-12-17',
  'objective': 'هدف',
  'expected_output': 'مخرج',
  'content_text': 'محتوى',
  'content_links': null,
  'started_at': '2026-12-01T10:00:00',
  'completed_at': null,
  'is_purged': purged,
  'current_stage_instance_id': currentStage,
  ...extra,
};

void main() {
  group('a post row', () {
    test('reads the column from the server pointer', () {
      final post = PostRow.fromEntity(_workflow())!;
      expect(post.postId, 383);
      expect(post.currentStageId, 1026);
      expect(post.title, 'تست');
      expect(post.contentText, 'محتوى');
      expect(post.projectId, 36);
      expect(post.monthlyPlanId, 83);
      expect(post.status, 'In Progress');
      expect(post.isPurged, isFalse);
    });

    test('a null pointer is no column, not the first column', () {
      final post = PostRow.fromEntity(_workflow(currentStage: null))!;
      expect(post.currentStageId, isNull);
    });

    test('an id sent as a string still reads', () {
      final post = PostRow.fromEntity({
        'workflow_instance_id': '383',
        'title': 'تست',
        'project_id': '36',
        'current_stage_instance_id': '1026',
      })!;
      expect(post.postId, 383);
      expect(post.projectId, 36);
      expect(post.currentStageId, 1026);
    });

    test('a row with no id is not a post', () {
      expect(PostRow.fromEntity({'title': 'بلا هوية'}), isNull);
    });

    test('purged is read from both shapes the feed has used', () {
      expect(PostRow.fromEntity(_workflow(purged: true))!.isPurged, isTrue);
      expect(
        PostRow.fromEntity(_workflow(extra: {'is_purged': 1}))!.isPurged,
        isTrue,
      );
    });
  });

  group('the mirror', () {
    late Directory tmp;

    setUp(() => tmp = Directory.systemTemp.createTempSync('posts'));
    tearDown(() => tmp.deleteSync(recursive: true));

    setUpAll(() => useSqliteLibrary(plainSqliteLibrary));

    test('posts() reads workflow rows and nothing else', () {
      final store = LocalStore.openForAccount(directory: tmp.path, userId: 1);
      store.upsertEntity(ChangeItem(
        entityType: 'workflow',
        entityId: '383',
        version: 1,
        updatedAt: '2026-12-17T10:00:00',
        changeKind: 'created',
        data: _workflow(),
      ));
      store.upsertEntity(ChangeItem(
        entityType: 'workflow',
        entityId: '384',
        version: 1,
        updatedAt: '2026-12-17T10:00:01',
        changeKind: 'created',
        data: _workflow(id: 384, currentStage: null),
      ));
      store.upsertEntity(ChangeItem(
        entityType: 'stage',
        entityId: '1026',
        version: 1,
        updatedAt: '2026-12-17T10:00:02',
        changeKind: 'created',
        data: {'stage_instance_id': 1026, 'workflow_instance_id': 383, 'stage_number': 2},
      ));

      final posts = store.posts();
      expect(posts.map((p) => p.postId), [384, 383], reason: 'newest id first');
      expect(posts.first.currentStageId, isNull);
      expect(posts.last.currentStageId, 1026);
      store.close();
    });

    test('a row the server blanked is not a post', () {
      final store = LocalStore.openForAccount(directory: tmp.path, userId: 1);
      store.upsertEntity(ChangeItem(
        entityType: 'workflow',
        entityId: '383',
        version: 1,
        updatedAt: '2026-12-17T10:00:00',
        changeKind: 'created',
        data: _workflow(),
      ));
      expect(store.posts(), hasLength(1));
      store.upsertEntity(const ChangeItem(
        entityType: 'workflow',
        entityId: '383',
        version: 2,
        updatedAt: '2026-12-17T11:00:00',
        changeKind: 'deleted',
        data: null,
      ));
      expect(store.posts(), isEmpty, reason: 'withheld records are blanked');
      store.close();
    });
  });
}
