import '../page_api.dart';
import 'sidebar_rail.dart';

/// Matches the web's paged project picker. Every request goes through the
/// active PageApi session; there is no account ID, fallback list or reuse
/// across sessions. Only non-archived projects become disclosure rows.
Future<List<ScopedProject>?> readScopedProjects(PageApi? api) async {
  if (api == null) return null;
  const size = 100;
  final visible = <ScopedProject>[];
  final seen = <int>{};
  for (var page = 1; page <= 100; page++) {
    final response = await api.get(
      '/internal/projects',
      query: {'page': '$page', 'page_size': '$size'},
    );
    final body = response.map;
    final items = body?['items'];
    if (!response.ok || items is! List) return null;
    for (final row in items) {
      if (row is! Map) return null;
      final id = row['project_id'];
      final name = row['name'];
      if (id is! int ||
          id <= 0 ||
          name is! String ||
          name.trim().isEmpty ||
          !seen.add(id))
        return null;
      // The project's own account manager rides along: the board's permission
      // gate needs it, and this reader used to throw it away (worker 6,
      // 2026-12-19). A row without one is still a project; it just carries no
      // account manager.
      final am = row['account_manager_user_id'];
      if (row['is_archived'] != true && row['archived_at'] == null)
        visible.add((id: id, label: name, amUserId: am is int ? am : null));
    }
    final total = body?['total'];
    if (items.length < size || (total is int && seen.length >= total)) {
      visible.sort(
        (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
      );
      return visible;
    }
  }
  return null;
}
