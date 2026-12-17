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

  group('publish steps', () {
    List<StageTemplateEntry> template(List<String> names) => [
          for (var i = 0; i < names.length; i++)
            StageTemplateEntry(templateStageId: 100 + i, number: i + 1, name: names[i]),
        ];

    test('the last three columns are the publish steps, in order', () {
      final steps = publishStepsFromTemplate(
          template(['Content', 'Media Production', 'Design', 'Review', 'Ready to Publish', 'Published']));
      expect(steps[103], BoardPublishStep.review);
      expect(steps[104], BoardPublishStep.readyToPublish);
      expect(steps[105], BoardPublishStep.published);
      expect(steps.containsKey(100), isFalse, reason: 'Content never lifts');
    });

    test('a custom column called Review does not get drag', () {
      // Six columns, the word "Review" appears twice: the roles are positions.
      final steps = publishStepsFromTemplate(
          template(['Content', 'Review', 'Design', 'Review', 'Ready to Publish', 'Published']));
      expect(steps.containsKey(101), isFalse);
      expect(steps[103], BoardPublishStep.review);
    });

    test('fewer than four columns means nothing lifts', () {
      expect(publishStepsFromTemplate(template(['Content', 'Review', 'Published'])), isEmpty);
      expect(publishStepsFromTemplate(const []), isEmpty);
    });

    test('the order comes from the numbers, not the array', () {
      final shuffled = [
        StageTemplateEntry(templateStageId: 5, number: 6, name: 'Published'),
        StageTemplateEntry(templateStageId: 1, number: 1, name: 'Content'),
        StageTemplateEntry(templateStageId: 4, number: 4, name: 'Review'),
        StageTemplateEntry(templateStageId: 2, number: 2, name: 'Media'),
        StageTemplateEntry(templateStageId: 6, number: 5, name: 'Ready'),
      ];
      final steps = publishStepsFromTemplate(shuffled);
      expect(steps[4], BoardPublishStep.review);
      expect(steps[6], BoardPublishStep.readyToPublish);
      expect(steps[5], BoardPublishStep.published);
    });
  });
}
