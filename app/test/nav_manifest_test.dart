import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/shell/nav_manifest.dart';
import 'package:gempire_desktop/src/shell/nav_session.dart';

Object? payload(String role) =>
    jsonDecode(File('test/fixtures/nav_$role.json').readAsStringSync());

void main() {
  test('the same parser gives the actual resolved owner and manager rails', () {
    final owner = NavManifest.tryRead(payload('owner'))!;
    final manager = NavManifest.tryRead(payload('manager'))!;
    expect(owner.groups, hasLength(8));
    expect(owner.links, hasLength(57));
    expect(manager.groups, hasLength(6));
    expect(manager.links, hasLength(19));
    for (final manifest in [owner, manager]) {
      expect(manifest.links.last, same(manifest.settings));
      expect(manifest.settings?.id, 'nav.settings');
      expect(
        manifest.groups.expand((group) => group.links),
        hasLength(manifest.links.length - 1),
      );
      expect(
        manifest.groups
            .expand((group) => group.links)
            .where((link) => link.disclosesProjects),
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
    expect(owner.groups.first.title, (ar: 'الرئيسية', en: 'Home'));
    expect(manager.groups.first.icon, 'home');
  });

  test(
    'route selection keeps duplicate links distinct and chooses the deepest match',
    () {
      final manifest = NavManifest.tryRead(payload('owner'))!;
      final projectLinks = manifest.links
          .where((link) => link.route == '/projects')
          .toList();
      expect(projectLinks, hasLength(2));
      for (final item in projectLinks) {
        expect(
          manifest.activeLink(item.route, selectedId: item.id),
          same(item),
        );
        expect(
          manifest.activeLink('${item.route}/17', selectedId: item.id),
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
      expect(NavManifest.tryRead({'items': raw}), isNull);
      expect(NavManifest.tryRead([raw.first, raw.first]), isNull);
      expect(
        NavManifest.tryRead([
          {...raw.first, 'group_icon': ''},
        ]),
        isNull,
      );
      expect(
        NavManifest.tryRead([
          {...raw.first, 'route': '//somewhere.invalid'},
        ]),
        isNull,
      );
      expect(NavManifest.tryRead([])?.links, isEmpty);
    },
  );

  test(
    'encrypted-store adapter seam keeps last valid rail on outage and clears on revocation',
    () async {
      final memory = <String, Object>{};
      var reply = (kind: NavFetchKind.ok, payload: payload('owner'));
      var revoked = false;
      NavSession newSession(String server, Map<String, Object> store) =>
          NavSession(
            origin: server,
            fetch: () async => reply,
            read: (key) => store[key],
            clear: store.remove,
            write: (key, value) => store[key] = value,
            onRevoked: () => revoked = true,
          );
      final first = newSession('https://erp.example.invalid', memory)
        ..restore();
      expect(first.manifest, isNull);
      await first.refresh();
      expect(first.manifest?.links, hasLength(57));
      first.dispose();

      final offline = newSession('https://erp.example.invalid', memory)
        ..restore();
      addTearDown(offline.dispose);
      expect(offline.manifest?.links, hasLength(57));
      reply = (kind: NavFetchKind.unavailable, payload: null);
      await offline.refresh();
      expect(offline.manifest?.links, hasLength(57));
      reply = (kind: NavFetchKind.ok, payload: 'not the contract');
      await offline.refresh();
      expect(offline.manifest?.links, hasLength(57));

      final anotherServer = newSession('https://other.example.invalid', memory)
        ..restore();
      final anotherAccount = newSession('https://erp.example.invalid', {})
        ..restore();
      addTearDown(anotherServer.dispose);
      addTearDown(anotherAccount.dispose);
      expect(anotherServer.manifest, isNull);
      expect(anotherAccount.manifest, isNull);

      reply = (kind: NavFetchKind.revoked, payload: null);
      await offline.refresh();
      expect(offline.manifest, isNull);
      expect(memory, isEmpty);
      expect(revoked, isTrue);
    },
  );

  test('a reply completed after lock cannot write to the cache', () async {
    final response = Completer<({NavFetchKind kind, Object? payload})>();
    final state = NavSession(
      origin: 'https://erp.example.invalid',
      fetch: () => response.future,
      read: (_) => null,
      write: (_, _) => fail('late write'),
      clear: (_) => fail('late clear'),
    );
    final waiting = state.refresh();
    state.dispose();
    response.complete((kind: NavFetchKind.ok, payload: payload('owner')));
    await waiting;
  });
}
