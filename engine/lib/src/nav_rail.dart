/// The rail, as the server sends it, and the rule that turns a stage template
/// into the two publish transitions a card may be dragged through.
///
/// Both are here rather than in a screen for the same reason: three surfaces
/// read them - the web, the phone and the PC - and a copy of either in a screen
/// is how two menus end up different. The rail comes from
/// `GET /internal/workspace/nav`, one flat list already ordered by
/// (group_order, order), and the desktop keeps a copy in its local store so the
/// menu is there with no line.
library;

import 'dart:convert';

/// One row of the rail: one thing a person can open.
class NavRow {
  const NavRow({
    required this.linkId,
    required this.groupCode,
    required this.groupOrder,
    required this.order,
    required this.route,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    required this.groupIcon,
    this.groupLabelAr = '',
    this.groupLabelEn = '',
    this.sectionCode,
    this.sectionCodes = const [],
    this.permissionScoped = false,
  });

  /// Stable identity of the link. The rail is keyed on this, never on a label:
  /// a renamed menu item is the same item.
  final String linkId;
  final String groupCode;
  final int groupOrder;
  final int order;
  final String route;
  final String labelAr;
  final String labelEn;

  /// Icon file name without the extension, to which a client appends `.svg`.
  final String icon;
  final String groupIcon;
  final String groupLabelAr;
  final String groupLabelEn;

  /// The section that decides whether this row is offered. Null for rows that
  /// every signed-in person sees.
  final String? sectionCode;

  /// Every section that gates this row, when it takes more than one.
  final List<String> sectionCodes;
  final bool permissionScoped;

  /// The label in the language being drawn, with the other as the fallback so
  /// a missing translation is never an empty row.
  String label(String language) {
    if (language == 'en') return labelEn.isNotEmpty ? labelEn : labelAr;
    return labelAr.isNotEmpty ? labelAr : labelEn;
  }

  String groupLabel(String language) {
    if (language == 'en') return groupLabelEn.isNotEmpty ? groupLabelEn : groupLabelAr;
    return groupLabelAr.isNotEmpty ? groupLabelAr : groupLabelEn;
  }

  static NavRow? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final linkId = '${raw['link_id'] ?? ''}';
    if (linkId.isEmpty) return null;
    final codes = raw['section_codes'];
    return NavRow(
      linkId: linkId,
      groupCode: '${raw['group_code'] ?? ''}',
      groupOrder: _int(raw['group_order']),
      order: _int(raw['order']),
      route: '${raw['route'] ?? ''}',
      labelAr: '${raw['label_ar'] ?? ''}',
      labelEn: '${raw['label_en'] ?? ''}',
      icon: '${raw['icon'] ?? ''}',
      groupIcon: '${raw['group_icon'] ?? ''}',
      groupLabelAr: '${raw['group_label_ar'] ?? ''}',
      groupLabelEn: '${raw['group_label_en'] ?? ''}',
      sectionCode: raw['section_code'] == null ? null : '${raw['section_code']}',
      sectionCodes: codes is List ? codes.map((c) => '$c').toList() : const [],
      permissionScoped: raw['permission_scoped'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'link_id': linkId,
        'group_code': groupCode,
        'group_order': groupOrder,
        'order': order,
        'route': route,
        'label_ar': labelAr,
        'label_en': labelEn,
        'icon': icon,
        'group_icon': groupIcon,
        'group_label_ar': groupLabelAr,
        'group_label_en': groupLabelEn,
        'section_code': sectionCode,
        'section_codes': sectionCodes,
        'permission_scoped': permissionScoped,
      };

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}

/// One heading in the rail and the rows under it.
class NavGroup {
  const NavGroup({
    required this.code,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    required this.order,
    required this.rows,
  });

  final String code;
  final String labelAr;
  final String labelEn;
  final String icon;
  final int order;
  final List<NavRow> rows;

  String label(String language) {
    if (language == 'en') return labelEn.isNotEmpty ? labelEn : labelAr;
    return labelAr.isNotEmpty ? labelAr : labelEn;
  }
}

/// The whole rail: groups in order, plus the rows that stand on their own.
///
/// Settings is the one row that is not a group on the web - it is a single
/// underlined link at the foot - so a group that holds exactly one row which
/// points at itself is kept apart rather than drawn as a heading with one item
/// under it.
class NavRail {
  const NavRail({required this.groups, required this.standalone});

  final List<NavGroup> groups;
  final List<NavRow> standalone;

  bool get isEmpty => groups.isEmpty && standalone.isEmpty;

  static const empty = NavRail(groups: [], standalone: []);

  /// The row a route opens, or null when this rail does not carry that route.
  ///
  /// A screen reads its title through this rather than keeping its own copy of
  /// the words, so a menu item and the page it opens cannot drift apart. Null
  /// is part of the contract: a PC that has not fetched the rail yet, or a
  /// route the server does not send, lets the caller keep its own word instead
  /// of drawing a blank header.
  NavRow? rowFor(String route) {
    for (final row in standalone) {
      if (row.route == route) return row;
    }
    for (final group in groups) {
      for (final row in group.rows) {
        if (row.route == route) return row;
      }
    }
    return null;
  }

  /// Builds the rail from the endpoint's flat list. Rows keep the server's
  /// order; nothing is sorted here, so the rail cannot disagree with the web
  /// about which item comes first.
  static NavRail fromRows(List<NavRow> rows) {
    final byGroup = <String, List<NavRow>>{};
    final order = <String, NavRow>{};
    for (final row in rows) {
      byGroup.putIfAbsent(row.groupCode, () => []).add(row);
      order.putIfAbsent(row.groupCode, () => row);
    }
    final groups = <NavGroup>[];
    final standalone = <NavRow>[];
    byGroup.forEach((code, groupRows) {
      final first = order[code]!;
      if (groupRows.length == 1 && groupRows.single.linkId == 'nav.$code') {
        standalone.add(groupRows.single);
        return;
      }
      groups.add(NavGroup(
        code: code,
        labelAr: first.groupLabelAr,
        labelEn: first.groupLabelEn,
        icon: first.groupIcon,
        order: first.groupOrder,
        rows: groupRows,
      ));
    });
    groups.sort((a, b) => a.order.compareTo(b.order));
    return NavRail(groups: groups, standalone: standalone);
  }

  /// Parses the endpoint's body: either a bare list or `{rows: [...]}`.
  static NavRail fromJson(Object? body) {
    final list = body is List ? body : (body is Map ? body['rows'] : null);
    if (list is! List) return empty;
    final rows = <NavRow>[];
    for (final raw in list) {
      final row = NavRow.fromJson(raw);
      if (row != null) rows.add(row);
    }
    return fromRows(rows);
  }

  /// Accept a current permission response atomically. A wrong-shaped reply
  /// must not overwrite a working cache with partial data or guessed labels.
  static NavRail? tryFromCurrentJson(Object? value) {
    final raw = value is List ? value : (value is Map ? value['rows'] : null);
    if (raw is! List) return null;
    final ids = <String>{};
    final slots = <(String, int)>{};
    final groups = <String, (int, String, String, String)>{};
    final orders = <int, String>{};
    final rows = <NavRow>[];
    final token = RegExp(r'^[a-z0-9][a-z0-9_.-]{0,95}$');
    final path = RegExp(r'^/(?:[a-z0-9][a-z0-9_-]*(?:/[a-z0-9][a-z0-9_-]*)*)?$');
    for (final item in raw) {
      if (item is! Map) return null;
      for (final key in ['link_id', 'group_code', 'icon', 'group_icon']) {
        final field = item[key];
        if (field is! String || !token.hasMatch(field)) return null;
      }
      for (final key in ['label_ar', 'label_en', 'group_label_ar', 'group_label_en']) {
        final field = item[key];
        if (field is! String || field.trim().isEmpty || field.length > 180) return null;
      }
      final route = item['route'];
      final scoped = item['permission_scoped'];
      final codes = item['section_codes'];
      if (route is! String || !path.hasMatch(route) || scoped is! bool ||
          codes is! List || codes.any((code) => code is! String || !token.hasMatch(code))) return null;
      final row = NavRow.fromJson(item)!;
      if (item['order'] is! int || item['group_order'] is! int ||
          row.order < 1 || row.groupOrder < 1 || !ids.add(row.linkId) ||
          !slots.add((row.groupCode, row.order))) return null;
      final group = (row.groupOrder, row.groupLabelAr, row.groupLabelEn, row.groupIcon);
      if (groups.putIfAbsent(row.groupCode, () => group) != group ||
          orders.putIfAbsent(row.groupOrder, () => row.groupCode) != row.groupCode) return null;
      rows.add(row);
    }
    rows.sort((a, b) => a.groupOrder != b.groupOrder
        ? a.groupOrder.compareTo(b.groupOrder) : a.order.compareTo(b.order));
    return fromRows(rows);
  }

  /// The whole rail as JSON, for the local copy.
  String encode() {
    final rows = <NavRow>[
      for (final group in groups) ...group.rows,
      ...standalone,
    ];
    return jsonEncode(rows.map((r) => r.toJson()).toList());
  }

  static NavRail decode(String? json) {
    if (json == null || json.isEmpty) return empty;
    try {
      return fromJson(jsonDecode(json));
    } on FormatException {
      // A cache written by an older build, or a half-written value: an empty
      // rail is honest, and the next sync replaces it.
      return empty;
    }
  }
}

/// The two transitions a card may be dragged through, in order.
///
/// He set the rule on 2026-12-17: only Review -> Ready to Publish and
/// Ready to Publish -> Published lift and accept a drop. Every other move is
/// the Move button.
enum BoardPublishStep { review, readyToPublish, published }

/// One column of the workspace's stage template, as the server orders it.
class StageTemplateEntry {
  const StageTemplateEntry({required this.templateStageId, required this.number, required this.name, this.nameEn = ''});

  final int templateStageId;
  final int number;
  final String name;
  final String nameEn;

  static StageTemplateEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['template_stage_id'] ?? raw['stage_instance_id'];
    if (id == null) return null;
    return StageTemplateEntry(
      templateStageId: NavRow._int(id),
      number: NavRow._int(raw['stage_number'] ?? raw['number']),
      name: '${raw['stage_name'] ?? raw['name'] ?? ''}',
      nameEn: '${raw['stage_name_en'] ?? raw['name_en'] ?? ''}',
    );
  }
}

/// Which stages carry a publish step, by position in the template.
///
/// **Never by label.** A workspace can rename a column to مراجعة or Review, and
/// a custom column with the same word must not acquire drag: the roles are the
/// last three positions of the ordered template, which is how the board itself
/// is described server-side ("content -> media -> design -> review -> publishing
/// station, then the post leaves the board when it is published").
///
/// Fewer than four stages means no roles at all: a template that is not the
/// pipeline gets no drag, and a card can still be moved with the Move button.
Map<int, BoardPublishStep> publishStepsFromTemplate(List<StageTemplateEntry> template) {
  final ordered = [...template]..sort((a, b) => a.number.compareTo(b.number));
  if (ordered.length < 4) return const {};
  final last = ordered.length - 1;
  return {
    ordered[last - 2].templateStageId: BoardPublishStep.review,
    ordered[last - 1].templateStageId: BoardPublishStep.readyToPublish,
    ordered[last].templateStageId: BoardPublishStep.published,
  };
}
