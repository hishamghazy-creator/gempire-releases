import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';

Object? payload(String role) =>
    jsonDecode(File('test/fixtures/nav_$role.json').readAsStringSync());

void main() {
  test('the same parser gives the actual resolved owner and manager rails', () {
    final owner = NavRail.tryFromCurrentJson(payload('owner'))!;
    final manager = NavRail.tryFromCurrentJson(payload('manager'))!;
    expect(owner.groups, hasLength(8));
    expect(owner.links, hasLength(57));
    expect(manager.groups, hasLength(6));
    expect(manager.links, hasLength(19));
    for (final manifest in [owner, manager]) {
      expect(manifest.links.last, same(manifest.settings));
      expect(manifest.settings?.linkId, 'nav.settings');
      expect(
        manifest.groups.expand((group) => group.rows),
        hasLength(manifest.links.length - 1),
      );
      expect(
        manifest.groups
            .expand((group) => group.rows)
            .where((link) => link.permissionScoped),
        hasLength(1),
      );
    }
    expect(
      owner.links.where((link) => link.route == '/control-panel/service-lines'),
      hasLength(2),
    );
    expect(
      manager.links.where(
        (link) => link.route == '/control-panel/service-lines',
      ),
      hasLength(1),
    );
    expect(
      (ar: owner.groups.first.labelAr, en: owner.groups.first.labelEn),
      (ar: 'الرئيسية', en: 'Home'),
    );
    expect(manager.groups.first.icon, 'home');
  });

  test(
    'route selection keeps duplicate links distinct and chooses the deepest match',
    () {
      final manifest = NavRail.tryFromCurrentJson(payload('owner'))!;
      final projectLinks = manifest.links
          .where((link) => link.route == '/projects')
          .toList();
      expect(projectLinks, hasLength(2));
      for (final item in projectLinks) {
        expect(
          manifest.activeLink(item.route, selectedId: item.linkId),
          same(item),
        );
        expect(
          manifest.activeLink('${item.route}/17', selectedId: item.linkId),
          same(item),
        );
      }
      expect(
        manifest.activeLink('/finance/payroll/records?x=1')?.title.en,
        'Payroll records',
      );
      expect(
        manifest.activeLink('/finance/payroll/records/3')?.title.en,
        'Payroll records',
      );
      expect(manifest.activeLink('/clients2'), isNull);
    },
  );

  test(
    'bad or mixed rows are rejected atomically, not filled from any table',
    () {
      final raw = (payload('manager') as List).cast<Map<String, dynamic>>();
      expect(NavRail.tryFromCurrentJson({'items': raw}), isNull);
      expect(NavRail.tryFromCurrentJson([raw.first, raw.first]), isNull);
      expect(
        NavRail.tryFromCurrentJson([
          {...raw.first, 'group_icon': ''},
        ]),
        isNull,
      );
      expect(
        NavRail.tryFromCurrentJson([
          {...raw.first, 'route': '//somewhere.invalid'},
        ]),
        isNull,
      );
      expect(NavRail.tryFromCurrentJson([])?.links, isEmpty);
    },
  );
}
