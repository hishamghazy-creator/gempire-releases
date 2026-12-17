/// The rail and the publish rule: two things three surfaces read, so the rules
/// live here rather than in a screen.
library;

import 'dart:convert';
import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:test/test.dart';

Map<String, dynamic> row({
  required String linkId,
  required String group,
  int groupOrder = 1,
  int order = 1,
  String route = '/x',
  String ar = 'بند',
  String en = 'Item',
  String groupAr = 'الرئيسية',
  String groupEn = 'Home',
  String icon = 'dashboard',
  String groupIcon = 'home',
}) =>
    {
      'link_id': linkId,
      'group_code': group,
      'group_order': groupOrder,
      'group_label_ar': groupAr,
      'group_label_en': groupEn,
      'order': order,
      'route': route,
      'label_ar': ar,
      'label_en': en,
      'icon': icon,
      'section_codes': <String>[],
      'section_code': null,
      'permission_scoped': false,
      'group_icon': groupIcon,
    };

void main() {
  group('the rail', () {
    test('folds rows into groups in the server order, and keeps settings apart', () {
      final rail = NavRail.fromJson([
        row(linkId: 'nav.home.dashboard', group: 'home', groupOrder: 1, order: 1, ar: 'لوحة التحكم', en: 'Dashboard'),
        row(linkId: 'nav.work.pipeline', group: 'work', groupOrder: 2, order: 1, ar: 'خط السير', en: 'Pipeline', groupAr: 'ورك ستيشن', groupEn: 'Workstation'),
        row(linkId: 'nav.work.day', group: 'work', groupOrder: 2, order: 2, ar: 'أعمال اليوم', en: 'My Day', groupAr: 'ورك ستيشن', groupEn: 'Workstation'),
        row(linkId: 'nav.settings', group: 'settings', groupOrder: 9, order: 1, ar: 'الإعدادات', en: 'Settings', groupAr: 'الإعدادات', groupEn: 'Settings'),
      ]);

      expect(rail.groups.map((g) => g.code), ['home', 'work']);
      expect(rail.groups.last.rows.map((r) => r.linkId), ['nav.work.pipeline', 'nav.work.day']);
      expect(rail.standalone.single.linkId, 'nav.settings', reason: 'one row that is its own link is not a heading');
    });

    test('a route finds its row, and an unknown route finds nothing', () {
      final rail = NavRail.fromRows([
        NavRow.fromJson(row(linkId: 'nav.att', group: 'hr', route: '/attendance', ar: 'بصمة الحضور'))!,
        NavRow.fromJson(row(linkId: 'nav.set', group: 'settings', route: '/settings', ar: 'الإعدادات'))!,
      ]);

      expect(rail.rowFor('/attendance')?.label('ar'), 'بصمة الحضور');
      // Settings stands apart from the groups, and still answers.
      expect(rail.rowFor('/settings')?.labelAr, 'الإعدادات');
      // A route the rail does not carry is null, not the nearest label: the
      // caller keeps its own word rather than showing the wrong page's title.
      expect(rail.rowFor('/not-a-page'), isNull);
      expect(NavRail.empty.rowFor('/attendance'), isNull);
    });

    test('a label falls back rather than going blank', () {
      final r = NavRow.fromJson(row(linkId: 'nav.x', group: 'x', ar: 'عملي', en: ''))!;
      expect(r.label('en'), 'عملي');
      expect(r.label('ar'), 'عملي');
    });

    test('a cached rail survives the round trip', () {
      final rail = NavRail.fromJson([row(linkId: 'nav.a', group: 'home'), row(linkId: 'nav.b', group: 'home', order: 2)]);
      final again = NavRail.decode(rail.encode());
      expect(again.groups.single.rows.map((r) => r.linkId), ['nav.a', 'nav.b']);
    });

    test('a broken cache is an empty rail, not a crash', () {
      expect(NavRail.decode('{not json').isEmpty, isTrue);
      expect(NavRail.decode(null).isEmpty, isTrue);
    });

    test('the real payload from the live API parses to 57 rows in 8 groups plus settings', () {
      final file = File('/downloads/nav-rail-v3-user1-117d92b0.json');
      if (!file.existsSync()) {
        markTestSkipped('the recorded payload is not in this checkout');
        return;
      }
      final rail = NavRail.fromJson(jsonDecode(file.readAsStringSync()));
      final total = rail.groups.fold<int>(0, (n, g) => n + g.rows.length) + rail.standalone.length;
      expect(total, 57);
      expect(rail.standalone.single.labelAr, 'الإعدادات');
      expect(rail.groups.first.rows.first.labelAr, 'لوحة التحكم');
      expect(rail.groups.map((g) => g.labelAr), [
        'الرئيسية',
        'ورك ستيشن',
        'مشاريعي',
        'الموارد البشرية',
        'المالية',
        'الأداء',
        'لوحة التحكم',
        'التواصل',
      ]);
    });
  });


  group('publish roles', () {
    // The live template, as the server sends it.
    final live = stageTemplateFrom({
      'stages': [
        {'template_stage_id': 1, 'stage_number': 1, 'stage_name': 'كونتنت', 'stage_name_en': 'Content', 'role': 'work'},
        {'template_stage_id': 2, 'stage_number': 2, 'stage_name': 'ميديا برودكشن', 'stage_name_en': 'Media Production', 'role': 'work'},
        {'template_stage_id': 3, 'stage_number': 3, 'stage_name': 'تصميم', 'stage_name_en': 'Design', 'role': 'work'},
        {'template_stage_id': 4, 'stage_number': 4, 'stage_name': 'مراجعة', 'stage_name_en': 'Review', 'role': 'review'},
        {'template_stage_id': 5, 'stage_number': 5, 'stage_name': 'جاهز للنشر', 'stage_name_en': 'Ready to Publish', 'role': 'publishing'},
      ],
      'is_management': true,
    });

    List<StageTemplateEntry> withRoles(List<String?> roles) => [
      for (var i = 0; i < roles.length; i++)
        StageTemplateEntry(
          templateStageId: 100 + i,
          number: i + 1,
          name: 'row $i',
          role: roles[i],
        ),
    ];

    test('the live template maps review and publishing, and nothing else', () {
      expect(live.map((e) => e.role), ['work', 'work', 'work', 'review', 'publishing']);
      final steps = publishStepsFromRoles(live);
      expect(steps, {4: BoardPublishStep.review, 5: BoardPublishStep.readyToPublish});
      expect(steps.containsKey(3), isFalse, reason: 'design is work, not review');
      expect(steps.values, isNot(contains(BoardPublishStep.published)));
    });

    test('a bare list parses the same as the wrapped body', () {
      final bare = stageTemplateFrom([
        {'template_stage_id': 5, 'stage_number': 5, 'stage_name': 'جاهز للنشر', 'role': 'publishing'},
        {'template_stage_id': 4, 'stage_number': 4, 'stage_name': 'مراجعة', 'role': 'review'},
      ]);
      expect(bare.map((e) => e.templateStageId), [4, 5], reason: 'sorted by number');
      expect(publishStepsFromRoles(bare), {4: BoardPublishStep.review, 5: BoardPublishStep.readyToPublish});
    });

    test('a missing role refuses the whole template', () {
      expect(publishStepsFromRoles(withRoles(['work', 'review', 'publishing', null])), isEmpty);
      expect(publishStepsFromRoles(withRoles([null, 'review', 'publishing'])), isEmpty);
    });

    test('a role this build has never seen refuses the whole template', () {
      for (final unknown in ['publish', 'approver', 'Review', 'REVIEW', ' work']) {
        expect(
          publishStepsFromRoles(withRoles(['work', 'review', 'publishing', unknown])),
          isEmpty,
          reason: 'role "$unknown" is not one of the three',
        );
      }
    });

    test('no review row, two review rows, or no publishing row refuses', () {
      expect(publishStepsFromRoles(withRoles(['work', 'work'])), isEmpty);
      expect(publishStepsFromRoles(withRoles(['review', 'review', 'publishing'])), isEmpty);
      expect(publishStepsFromRoles(withRoles(['work', 'review'])), isEmpty);
    });

    test('a publishing row before the review row refuses', () {
      expect(publishStepsFromRoles(withRoles(['publishing', 'review'])), isEmpty);
    });

    test('an empty template is no drag, not an error', () {
      expect(publishStepsFromRoles(const []), isEmpty);
      expect(stageTemplateFrom(null), isEmpty);
      expect(stageTemplateFrom(const {'is_management': true}), isEmpty);
    });
  });
}
