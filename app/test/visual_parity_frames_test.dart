// Frames, not goldens: pictures of the shell and three pages at 1440 wide, so
// a visual change can be looked at instead of read.
//
//   GEMPIRE_PARITY_FRAMES_DIR=/tmp/frames-after flutter test \
//     test/visual_parity_frames_test.dart
//
// Without the environment variable the test still runs its assertions and
// writes nothing, so the suite stays green on a machine with no output folder.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/screens/board_data.dart';
import 'package:gempire_desktop/src/screens/clients/clients_list_page.dart';
import 'package:gempire_desktop/src/screens/home/company_today_page.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_desktop/src/shell/workspace_chrome.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

const _frameKey = ValueKey('parity-frame');

const _clientRows = <Map<String, Object?>>[
  {
    'client_id': 29,
    'name': 'KEMI',
    'classification_tier_id': 2,
    'onboarding_status': 'Active',
    'account_manager_user_id': 7,
    'created_at': '2026-03-04T09:12:00Z',
    'phone': '+20 100 000 0000',
    'address': 'طنطا، الغربية',
    'email': 'hello@kemi.example',
    'notes': 'عميل رئيسي',
    'status': 'Active',
    'is_archived': false,
    'client_type': 'شركات',
    'project_specs': 'حملات سوشيال ومحتوى شهري',
    'short_brief': 'براند ملابس',
  },
  {
    'client_id': 31,
    'name': 'THE CREPE COMPANY',
    'classification_tier_id': 1,
    'onboarding_status': 'Onboarding',
    'account_manager_user_id': null,
    'created_at': '2026-05-19T10:00:00Z',
    'phone': null,
    'address': null,
    'email': null,
    'notes': null,
    'status': 'Suspended',
    'is_archived': false,
    'client_type': null,
    'project_specs': null,
    'short_brief': null,
  },
  {
    'client_id': 34,
    'name': 'ميديجلو',
    'classification_tier_id': null,
    'onboarding_status': 'Prospect',
    'account_manager_user_id': 9,
    'created_at': '2026-07-01T08:00:00Z',
    'phone': null,
    'address': null,
    'email': null,
    'notes': null,
    'status': 'Active',
    'is_archived': false,
    'client_type': null,
    'project_specs': null,
    'short_brief': null,
  },
];

const _clients = {'items': _clientRows, 'page': 1, 'page_size': 25, 'total': 3};

const _tiers = [
  {'tier_id': 1, 'tier_name': 'استراتيجي'},
  {'tier_id': 2, 'tier_name': 'أساسي'},
];

const _services = [
  {'service_id': 1, 'name': 'سوشيال ميديا', 'status': 'active'},
  {'service_id': 2, 'name': 'إنتاج فيديو', 'status': 'active'},
];

class _FrameApi extends PageApi {
  _FrameApi({this.answers = const {}}) : super.fake(const ApiResult.ok(null));

  final Map<String, ApiResult> answers;

  ApiResult _answer(String path) =>
      answers[path] ?? const ApiResult.ok({'items': []});

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => _answer(path);
}

/// A fixed board so the frame shows columns and cards, not an empty state.
class _BoardFixture extends BoardData {
  @override
  final projects = const [BoardProject(1, 'KEMI')];
  @override
  BoardProject get activeProject => projects.first;
  @override
  void selectProject(int projectId) {}
  @override
  List<BoardMonth> get months => const [BoardMonth('2026-12', 'ديسمبر 2026')];
  @override
  BoardMonth get activeMonth => months.first;
  @override
  void selectMonth(String monthId) {}
  @override
  List<BoardStage> get stages => const [
    BoardStage(id: 1, label: 'كونتنت', isContent: true, stageInstanceIds: {1}),
    BoardStage(id: 2, label: 'ميديا برودكشن', stageInstanceIds: {2}),
    BoardStage(id: 3, label: 'تصميم', stageInstanceIds: {3}),
    BoardStage(id: 4, label: 'مراجعة', stageInstanceIds: {4}),
    BoardStage(id: 5, label: 'جاهز للنشر', stageInstanceIds: {5}),
    BoardStage(id: 6, label: 'تم النشر', stageInstanceIds: {6}),
  ];
  @override
  List<BoardPost> get cards => const [
    BoardPost(
      postId: 101,
      title: 'منتج جديد',
      columnStageId: 1,
      status: 'Draft',
      projectId: 1,
      monthlyPlanId: 1,
    ),
    BoardPost(
      postId: 102,
      title: 'ريلز العيد',
      columnStageId: 3,
      status: 'In Progress',
      projectId: 1,
      monthlyPlanId: 1,
    ),
    BoardPost(
      postId: 103,
      title: 'بوست الخميس',
      columnStageId: 3,
      status: 'In Progress',
      projectId: 1,
      monthlyPlanId: 1,
    ),
    BoardPost(
      postId: 104,
      title: 'بوست الجمعة',
      columnStageId: 6,
      status: 'Completed',
      projectId: 1,
      monthlyPlanId: 1,
    ),
  ];
  @override
  bool canCreate(int stageId) => false;
  @override
  bool canAssign(int postId) => false;
  @override
  bool canMove(int postId) => false;
  @override
  Future<List<BoardDestination>> assignmentStages(int postId) async => const [];
  @override
  Future<List<BoardPerson>> departmentPeople(int postId, int stageId) async =>
      const [];
  @override
  Future<BoardAssignment> assign(int postId, int stageId, int personId) async =>
      throw UnsupportedError('read-only fixture');
  @override
  Future<List<BoardDestination>> moveStages(int postId) async => const [];
  @override
  Future<void> move(int postId, int stageId) async =>
      throw UnsupportedError('read-only fixture');
  @override
  Future<void> createContent(int stageId, String title) async =>
      throw UnsupportedError('read-only fixture');
  @override
  BoardCardDetails? details(int postId) =>
      const BoardCardDetails(projectLabel: 'KEMI', monthLabel: 'ديسمبر 2026');
  @override
  List<BoardPostStage> stagesOf(int postId) => const [
    BoardPostStage(
      stageInstanceId: 11,
      number: 1,
      name: 'كونتنت',
      status: 'In Progress',
    ),
  ];
}

AppState _boardApp() {
  TaskRow card(int id, String title, int stage) => TaskRow(
    taskId: id,
    title: title,
    description: '',
    status: 'In Progress',
    dueDate: '2026-12-17',
    stageId: stage,
    syncState: 'synced',
    syncNote: null,
    hidden: false,
  );
  final app = AppState();
  app.seed(
    userName: 'HISHAM GHAZY',
    online: true,
    queued: 0,
    lastSync: DateTime(2026, 12, 19, 22, 40),
    stages: [
      for (final (i, name) in <String>[
        'جونتت',
        'ميديا برودكشن',
        'تصميم',
        'مراجعة',
        'جاهز للنشر',
        'تم النشر',
      ].indexed)
        StageRow(
          stageId: i + 1,
          workflowId: 1,
          number: i + 1,
          name: name,
          status: i == 5 ? 'Completed' : 'In Progress',
        ),
    ],
    tasks: [
      card(1, 'بوست Black Stone', 3),
      card(2, 'فيديو كامبين', 2),
      card(3, 'كاروسيل تصميم', 3),
      card(4, 'مراجعة نص', 4),
      card(5, 'ريبورت شهر ديسمبر', 1),
    ],
  );
  return app;
}

Widget _shell({required Widget body, String route = '/', int unread = 3}) {
  final owner = NavRail.tryFromCurrentJson(payload('owner'))!;
  return RepaintBoundary(
    key: _frameKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: workspaceTheme(true),
      home: Scaffold(
        body: DesktopShell(
          manifest: owner,
          chromeTheme: workspaceTheme,
          colors: workspaceColors,
          icons: workspaceIcon,
          brandMark: workspaceBrand(),
          accountName: 'HISHAM GHAZY',
          online: true,
          syncLabel: 'تمت مزامنة كل التغييرات',
          unread: unread,
          mailUnread: 12,
          notifications: const [
            (
              kind: 'assignment',
              title: 'تم إسناد مهمة تصميم إليك',
              time: '2026-12-19 22:31',
            ),
            (
              kind: 'approval',
              title: 'بوست جاهز للمراجعة: Black Stone',
              time: '2026-12-19 21:58',
            ),
          ],
          version: '1.3.148',
          initialRoute: route,
          onSignOut: () {},
          onSleep: () {},
          loadProjects: () async => const [],
          body: (context, destination, arabic, onBack) => body,
        ),
      ),
    ),
  );
}

Future<void> _save(WidgetTester tester, String name) async {
  final dir = Platform.environment['GEMPIRE_PARITY_FRAMES_DIR'];
  debugPrint(
    'frame $name: dpr=${tester.view.devicePixelRatio} '
    'physical=${tester.view.physicalSize} '
    'boundary=${tester.getSize(find.byKey(_frameKey))}',
  );
  if (dir == null) return;
  Directory(dir).createSync(recursive: true);
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_frameKey),
    );
    final image = await boundary.toImage();
    final encoded = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    File('$dir/$name.png').writeAsBytesSync(encoded.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Cairo',
    )..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'))).load();
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (sdk != null) {
      final latin = File(
        '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      );
      if (latin.existsSync()) {
        await (FontLoader('Segoe UI')..addFont(
              Future.value(ByteData.sublistView(latin.readAsBytesSync())),
            ))
            .load();
        await (FontLoader('Proxima Nova')..addFont(
              Future.value(ByteData.sublistView(latin.readAsBytesSync())),
            ))
            .load();
      }
      final material = File(
        '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (material.existsSync()) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(material.readAsBytesSync())),
            ))
            .load();
      }
    }
  });

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('frame: the shell around the Home page', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppState()..seed(userName: 'HISHAM GHAZY');
    final api = _FrameApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    addTearDown(app.dispose);
    await tester.pumpWidget(
      _shell(
        body: CompanyTodayPage(
          app: app,
          api: api,
          onOpen: (_) {},
          now: () => DateTime(2026, 12, 19, 22, 45),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('الوصول السريع'), findsOneWidget);
    await _save(tester, '01-shell-home');
  });

  testWidgets('frame: the production board', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = _boardApp();
    addTearDown(app.dispose);
    // The board is the shell's body at runtime and inherits the app theme, so
    // this frame uses the app's own theme rather than the chrome theme.
    await tester.pumpWidget(
      RepaintBoundary(
        key: _frameKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ErpTheme.build(
            fontFamily: 'Proxima Nova',
            fontFamilyFallback: const ['Cairo'],
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: BoardScreen(app: app, data: _BoardFixture()),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    await _save(tester, '02-board');
  });

  testWidgets('frame: the shell around the clients list', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _FrameApi(
      answers: {
        '/internal/clients': const ApiResult.ok(_clients),
        '/internal/clients/classification-tiers': const ApiResult.ok(_tiers),
        '/service-lines': const ApiResult.ok(_services),
      },
    );
    await tester.pumpWidget(
      _shell(
        body: ClientsListPage(
          api: api,
          lastSync: DateTime(2026, 12, 19, 22, 40),
        ),
        route: '/clients',
      ),
    );
    await _settle(tester);
    expect(find.text('KEMI'), findsOneWidget);
    await _save(tester, '03-shell-clients');
  });

  testWidgets('frame: the chrome alone', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_shell(body: const SizedBox.expand(), route: '/'));
    await _settle(tester);
    await _save(tester, '04-shell-only');
  });
}
