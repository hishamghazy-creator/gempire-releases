/// The rule that keeps a page title and the menu item that opens it from
/// drifting apart, and the one route where they are meant to differ.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/rail_titles.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_sync/gempire_sync.dart';

void main() {
  test('no rail yet: the page keeps its own word rather than a blank header', () {
    final app = AppState();
    addTearDown(app.dispose);
    expect(railTitle(app, RailRoutes.attendance, Ar.attendance), Ar.attendance);
    expect(railTitle(app, RailRoutes.notifications, Ar.notifications), Ar.notifications);
  });

  test('the rail carries the route: its label wins, in Arabic', () {
    final app = AppState();
    addTearDown(app.dispose);
    app.navRail = NavRail.fromJson([
      {
        'link_id': 'nav.hr.attendance',
        'group_code': 'hr',
        'group_order': 4,
        'order': 1,
        'route': '/attendance',
        'label_ar': 'بصمة الحضور',
        'label_en': 'Attendance punch',
      },
    ]);
    expect(railTitle(app, RailRoutes.attendance, 'كلمة احتياطية'), 'بصمة الحضور');
  });

  test('a route the rail does not send falls back instead of guessing', () {
    final app = AppState();
    addTearDown(app.dispose);
    app.navRail = NavRail.fromJson([
      {'link_id': 'nav.x', 'group_code': 'g', 'group_order': 1, 'order': 1, 'route': '/elsewhere', 'label_ar': 'حاجة'},
    ]);
    expect(railTitle(app, RailRoutes.attendance, Ar.attendance), Ar.attendance);
  });

}
