import 'package:gempire_sync/gempire_sync.dart';
export 'package:gempire_sync/gempire_sync.dart' show NavRail, NavRow, NavGroup;

typedef NavLabel = ({String ar, String en});

extension NavLabelLanguage on NavLabel {
  String forLanguage(bool arabic) => arabic ? ar : en;
}

extension RailPresentation on NavRail {
  Iterable<NavRow> get links sync* {
    for (final group in groups) {
      yield* group.rows;
    }
    yield* standalone;
  }

  NavRow? get settings =>
      standalone.where((r) => r.linkId == 'nav.settings').firstOrNull;

  /// A known route can have two clickable rows. A click pins its stable ID;
  /// a direct route uses the longest matching path, with only one active row.
  NavRow? activeLink(String route, {String? selectedId}) {
    final path = Uri.tryParse(route)?.path;
    if (path == null) return null;
    final candidates = links.where(
      (r) =>
          r.route == path || (r.route != '/' && path.startsWith('${r.route}/')),
    );
    return candidates.fold(null, (current, row) {
      if (current == null ||
          row.route.length > current.route.length ||
          (row.route.length == current.route.length &&
              row.linkId == selectedId))
        return row;
      return current;
    });
  }
}

extension RowPresentation on NavRow {
  NavLabel get title => (ar: labelAr, en: labelEn);
}
