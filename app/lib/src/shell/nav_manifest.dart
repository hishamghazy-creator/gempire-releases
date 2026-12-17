/// The resolved menu returned by GET /internal/workspace/nav. The client only
/// validates and displays it. It never supplies missing permissions or labels.
class NavManifest {
  NavManifest._(this.links, this.groups, this.settings, this._raw);

  final List<NavLink> links;
  final List<NavGroup> groups;
  final NavLink? settings;
  final List<Map<String, Object?>> _raw;

  List<Map<String, Object?>> get json => _raw;

  static NavManifest? tryRead(Object? value) {
    if (value is! List) return null;
    final links = <NavLink>[];
    final ids = <String>{};
    final groups = <String, List<NavLink>>{};
    final groupOrders = <int, String>{};
    final rows = <Map<String, Object?>>[];
    NavLink? settings;
    for (final row in value) {
      if (row is! Map<String, dynamic>) return null;
      final link = NavLink._read(row);
      if (link == null || !ids.add(link.id)) return null;
      links.add(link);
      rows.add(Map<String, Object?>.unmodifiable(row));
      if (link.id == 'nav.settings') {
        settings = link;
        continue;
      }
      if (groupOrders.putIfAbsent(link.groupOrder, () => link.groupCode) !=
          link.groupCode) {
        return null;
      }
      final sameGroup = groups.putIfAbsent(link.groupCode, () => []);
      if (sameGroup.isNotEmpty &&
          (sameGroup.first.groupOrder != link.groupOrder ||
              sameGroup.first.groupIcon != link.groupIcon ||
              sameGroup.first.groupTitle != link.groupTitle ||
              sameGroup.any((prior) => prior.order == link.order))) {
        return null;
      }
      sameGroup.add(link);
    }
    final sortedGroups = groups.values.map((items) {
      items.sort((a, b) => a.order.compareTo(b.order));
      final first = items.first;
      return NavGroup(
        first.groupCode,
        first.groupOrder,
        first.groupTitle,
        first.groupIcon,
        List.unmodifiable(items),
      );
    }).toList()..sort((a, b) => a.order.compareTo(b.order));
    return NavManifest._(
      List.unmodifiable([
        for (final group in sortedGroups) ...group.links,
        if (settings != null) settings,
      ]),
      List.unmodifiable(sortedGroups),
      settings,
      List.unmodifiable(rows),
    );
  }

  /// Shared routes remain separate links. A click pins the exact clicked ID;
  /// a route opened by another control falls back to a single best match.
  NavLink? activeLink(String route, {String? selectedId}) {
    final path = Uri.tryParse(route)?.path;
    if (path == null) return null;
    final exact = links.where((link) => link.route == path).toList();
    if (exact.isNotEmpty) {
      return exact.where((link) => link.id == selectedId).firstOrNull ??
          exact.first;
    }
    final parents =
        links
            .where(
              (link) => link.route != '/' && path.startsWith('${link.route}/'),
            )
            .toList()
          ..sort((a, b) => b.route.length.compareTo(a.route.length));
    if (parents.isEmpty) return null;
    final best = parents.where(
      (link) => link.route.length == parents.first.route.length,
    );
    return best.where((link) => link.id == selectedId).firstOrNull ??
        best.first;
  }
}

class NavGroup {
  const NavGroup(this.code, this.order, this.title, this.icon, this.links);
  final String code;
  final int order;
  final NavLabel title;
  final String icon;
  final List<NavLink> links;
}

typedef NavLabel = ({String ar, String en});

extension NavLabelLanguage on NavLabel {
  String forLanguage(bool arabic) => arabic ? ar : en;
}

class NavLink {
  const NavLink._({
    required this.id,
    required this.route,
    required this.title,
    required this.icon,
    required this.order,
    required this.groupCode,
    required this.groupOrder,
    required this.groupTitle,
    required this.groupIcon,
    required this.disclosesProjects,
    required this.sectionCodes,
  });

  final String id;
  final String route;
  final NavLabel title;
  final String icon;
  final int order;
  final String groupCode;
  final int groupOrder;
  final NavLabel groupTitle;
  final String groupIcon;
  final bool disclosesProjects;
  final List<String> sectionCodes;

  static final _token = RegExp(r'^[a-z0-9][a-z0-9_.-]{0,95}$');
  static final _path = RegExp(
    r'^/(?:[a-z0-9][a-z0-9_-]*(?:/[a-z0-9][a-z0-9_-]*)*)?$',
  );

  static NavLink? _read(Map<String, dynamic> row) {
    String? text(String key) {
      final value = row[key];
      return value is String && value.trim().isNotEmpty && value.length <= 180
          ? value
          : null;
    }

    String? token(String key) {
      final value = text(key);
      return value != null && _token.hasMatch(value) ? value : null;
    }

    final id = token('link_id');
    final group = token('group_code');
    final icon = token('icon');
    final groupIcon = token('group_icon');
    final order = row['order'];
    final groupOrder = row['group_order'];
    final route = text('route');
    final ar = text('label_ar');
    final en = text('label_en');
    final groupAr = text('group_label_ar');
    final groupEn = text('group_label_en');
    final codes = row['section_codes'];
    final disclosure = row['permission_scoped'];
    if (id == null ||
        group == null ||
        icon == null ||
        groupIcon == null ||
        order is! int ||
        order < 1 ||
        groupOrder is! int ||
        groupOrder < 1 ||
        route == null ||
        !_path.hasMatch(route) ||
        ar == null ||
        en == null ||
        groupAr == null ||
        groupEn == null ||
        disclosure is! bool ||
        codes is! List ||
        codes.any((code) => code is! String || !_token.hasMatch(code))) {
      return null;
    }
    return NavLink._(
      id: id,
      route: route,
      title: (ar: ar, en: en),
      icon: icon,
      order: order,
      groupCode: group,
      groupOrder: groupOrder,
      groupTitle: (ar: groupAr, en: groupEn),
      groupIcon: groupIcon,
      disclosesProjects: disclosure,
      sectionCodes: List<String>.unmodifiable(codes),
    );
  }
}
