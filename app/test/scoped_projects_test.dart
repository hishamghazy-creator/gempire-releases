import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/shell/scoped_projects.dart';
import 'package:gempire_sync/gempire_sync.dart';

class _Pages implements ApiTransport {
  final List<ApiRequest> requests = [];
  @override
  Future<ApiResult> send(ApiRequest request) async {
    requests.add(request);
    if (requests.length == 1) {
      return ApiResult.ok({
        'total': 101,
        'items': [
          for (var i = 1; i <= 100; i++)
            {'project_id': i, 'name': 'Project $i', 'is_archived': i > 1},
        ],
      });
    }
    return const ApiResult.ok({
      'total': 101,
      'items': [
        {'project_id': 101, 'name': 'A visible project'},
      ],
    });
  }
}

void main() {
  test(
    'disclosure requests all authorized pages and never displays archived rows',
    () async {
      final app = AppState()..seed(userName: 'fixture');
      addTearDown(app.dispose);
      final transport = _Pages();
      final projects = await readScopedProjects(
        PageApi(app: app, transport: transport),
      );
      expect(projects, [
        (id: 101, label: 'A visible project', amUserId: null),
        (id: 1, label: 'Project 1', amUserId: null),
      ]);
      expect(
        transport.requests.map((r) => r.path),
        everyElement('/internal/projects'),
      );
      expect(transport.requests.map((r) => r.query), [
        {'page': '1', 'page_size': '100'},
        {'page': '2', 'page_size': '100'},
      ]);
    },
  );

  test(
    'permission failure never appears as a list of zero eligible projects',
    () async {
      expect(
        await readScopedProjects(PageApi.fake(const ApiResult.unauthorized())),
        isNull,
      );
      expect(
        await readScopedProjects(
          PageApi.fake(const ApiResult.ok({'items': []})),
        ),
        isEmpty,
      );
    },
  );
}
