/// Renders of the communication area of the desktop program, drawn inside the
/// real shell at the office PC's window size (1440x900, Arabic, right to left).
///
/// Each golden is the program's own widgets on data shaped exactly like the
/// server's payloads, so a reviewer can put the picture next to the web page and
/// see the same folders, rooms, counts and words.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/communication/communication_center_page.dart';
import 'package:gempire_desktop/src/screens/communication/mail_page.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_desktop/src/shell/workspace_chrome.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

/// Answers each page path with the body the server would send. A path the test
/// did not describe answers 404, so a screen that asks for something unexpected
/// draws its own "could not read" state instead of a fake success.
class _FixtureTransport implements ApiTransport {
  _FixtureTransport(this.routes);

  final Map<String, Object?> routes;

  @override
  Future<ApiResult> send(ApiRequest request) async {
    final body = routes[request.path];
    if (body == null) return const ApiResult.notFound();
    return ApiResult.ok(body);
  }
}

Map<String, Object?> _person(int id, String name, [String? email]) => {
  'user_id': id,
  'name': name,
  'email': email,
};

Map<String, Object?> _mail({
  required int id,
  required String from,
  required int fromId,
  required String subject,
  required String snippet,
  required String date,
  bool read = true,
  bool starred = false,
  bool draft = false,
  int attachments = 0,
  int thread = 1,
}) => {
  'message_id': id,
  'thread_id': id,
  'sender': _person(fromId, from, 'staff$fromId@g-empire.net'),
  'to': [_person(1, 'هشام غازي', 'hisham@g-empire.net')],
  'subject': subject,
  'snippet': snippet,
  'date': date,
  'is_draft': draft,
  'is_read': read,
  'is_starred': starred,
  'is_trashed': false,
  'in_sent': false,
  'attachment_count': attachments,
  'thread_count': thread,
};

final Map<String, Object?> _fixtures = {
  '/internal/mail/folders': {
    'my_address': 'hisham@g-empire.net',
    'inbox_unread': 3,
    'inbox_total': 42,
    'starred': 5,
    'drafts': 2,
    'trash': 7,
    'trash_retention_days': 30,
  },
  '/internal/mail/messages': {
    'folder': 'inbox',
    'items': [
      _mail(
        id: 101,
        from: 'ألاء',
        fromId: 4,
        subject: 'مراجعة بوست العيد الوطني',
        snippet: 'البوست جاهز، محتاج موافقتك على الصورة قبل النشر بكرة',
        date: '2026-12-19T18:12:00Z',
        read: false,
        attachments: 2,
        thread: 2,
      ),
      _mail(
        id: 102,
        from: 'مصطفى غازي',
        fromId: 6,
        subject: 'عقد THE CREPE COMPANY',
        snippet: 'العميل وافق على الباقة السنوية، الملف مرفق',
        date: '2026-12-19T15:40:00Z',
        read: false,
        starred: true,
        attachments: 1,
      ),
      _mail(
        id: 103,
        from: 'بسنت',
        fromId: 9,
        subject: 'مسودة خطة الشهر الجاي',
        snippet: 'شوف الشكل ده لو مناسب قبل ما أبعت للفريق',
        date: '2026-12-19T11:05:00Z',
        read: false,
        draft: true,
      ),
      _mail(
        id: 104,
        from: 'سلمى',
        fromId: 7,
        subject: 'مواعيد التصوير الأسبوع الجاي',
        snippet: 'التصوير يوم التلات الساعة ١١ في المكتب',
        date: '2026-12-18T20:30:00Z',
      ),
      _mail(
        id: 105,
        from: 'طقا',
        fromId: 8,
        subject: 'تسليم شغل ميديجلو',
        snippet: 'الفيديوهات اترفعت على الدرايف',
        date: '2026-12-18T12:00:00Z',
      ),
    ],
    'page': 1,
    'page_size': 50,
    'total': 42,
  },
  '/internal/mail/messages/101': {
    'focus_message_id': 101,
    'subject': 'مراجعة بوست العيد الوطني',
    'messages': [
      {
        'message_id': 100,
        'thread_id': 101,
        'sender': _person(4, 'ألاء', 'alaa@g-empire.net'),
        'to': [_person(1, 'هشام غازي', 'hisham@g-empire.net')],
        'cc': [],
        'bcc': [],
        'subject': 'مراجعة بوست العيد الوطني',
        'body': 'مساء الخير،\n\nالبوست جاهز للنشر بكرة الساعة ١٠. الصورة معمولة بمقاس الإنستجرام والفيديو ١٥ ثانية.\n\nمحتاجة موافقتك على الصورة قبل النشر.',
        'is_draft': false,
        'date': '2026-12-19T16:00:00Z',
        'sent_at': '2026-12-19T16:00:00Z',
        'is_read': true,
        'is_starred': false,
        'is_trashed': false,
        'attachments': [
          {'attachment_id': 51, 'filename': 'eid-post.png', 'content_type': 'image/png', 'size_bytes': 1843200},
          {'attachment_id': 52, 'filename': 'eid-reel.mp4', 'content_type': 'video/mp4', 'size_bytes': 12582912},
        ],
      },
      {
        'message_id': 101,
        'thread_id': 101,
        'sender': _person(4, 'ألاء', 'alaa@g-empire.net'),
        'to': [_person(1, 'هشام غازي', 'hisham@g-empire.net')],
        'cc': [_person(6, 'مصطفى غازي', 'mostapha@g-empire.net')],
        'bcc': [],
        'subject': 'مراجعة بوست العيد الوطني',
        'body': 'نسيت أقول إن التصوير اتأجل لبعد بكرة، فالموعد في الإعلان ممكن يتغير.',
        'is_draft': false,
        'date': '2026-12-19T18:12:00Z',
        'sent_at': '2026-12-19T18:12:00Z',
        'is_read': false,
        'is_starred': false,
        'is_trashed': false,
        'attachments': [],
      },
    ],
  },
  '/internal/mail/directory': [
    {'user_id': 4, 'name': 'ألاء', 'email': 'alaa@g-empire.net', 'job_title': 'HR'},
    {'user_id': 6, 'name': 'مصطفى غازي', 'email': 'mostapha@g-empire.net', 'job_title': 'Owner'},
    {'user_id': 7, 'name': 'سلمى', 'email': 'salma@g-empire.net', 'job_title': 'Account Manager'},
    {'user_id': 8, 'name': 'طقا', 'email': 'toqa@g-empire.net', 'job_title': 'Designer'},
  ],
  '/communications/rooms': [
    {
      'room_id': 1,
      'room_type': 'direct',
      'title': null,
      'created_by_user_id': 1,
      'created_at': '2026-12-18T09:00:00Z',
      'archived_at': null,
      'participants': [
        {'participant_id': 1, 'participant_type': 'employee', 'app_user_id': 1, 'client_contact_id': null, 'client_portal_user_id': null, 'participant_role': 'manager', 'joined_at': '2026-12-18T09:00:00Z', 'left_at': null},
        {'participant_id': 2, 'participant_type': 'employee', 'app_user_id': 4, 'client_contact_id': null, 'client_portal_user_id': null, 'participant_role': 'member', 'joined_at': '2026-12-18T09:00:00Z', 'left_at': null},
      ],
      'contexts': [],
    },
    {
      'room_id': 2,
      'room_type': 'group',
      'title': 'فريق ميديجلو',
      'created_by_user_id': 1,
      'created_at': '2026-12-17T09:00:00Z',
      'archived_at': null,
      'participants': [
        {'participant_id': 3, 'participant_type': 'employee', 'app_user_id': 1, 'client_contact_id': null, 'client_portal_user_id': null, 'participant_role': 'manager', 'joined_at': '2026-12-17T09:00:00Z', 'left_at': null},
        {'participant_id': 4, 'participant_type': 'employee', 'app_user_id': 7, 'client_contact_id': null, 'client_portal_user_id': null, 'participant_role': 'member', 'joined_at': '2026-12-17T09:00:00Z', 'left_at': null},
        {'participant_id': 5, 'participant_type': 'employee', 'app_user_id': 8, 'client_contact_id': null, 'client_portal_user_id': null, 'participant_role': 'member', 'joined_at': '2026-12-17T09:00:00Z', 'left_at': null},
      ],
      'contexts': [
        {'context_id': 1, 'context_type': 'project', 'context_entity_id': 14},
      ],
    },
    {
      'room_id': 3,
      'room_type': 'direct',
      'title': null,
      'created_by_user_id': 6,
      'created_at': '2026-12-16T09:00:00Z',
      'archived_at': null,
      'participants': [
        {'participant_id': 6, 'participant_type': 'employee', 'app_user_id': 6, 'client_contact_id': null, 'client_portal_user_id': null, 'participant_role': 'manager', 'joined_at': '2026-12-16T09:00:00Z', 'left_at': null},
        {'participant_id': 7, 'participant_type': 'client_contact', 'app_user_id': null, 'client_contact_id': 12, 'client_portal_user_id': null, 'participant_role': 'member', 'joined_at': '2026-12-16T09:00:00Z', 'left_at': null},
      ],
      'contexts': [],
    },
    {
      'room_id': 4,
      'room_type': 'mixed',
      'title': 'THE CREPE COMPANY · تسليم شهر ديسمبر',
      'created_by_user_id': 1,
      'created_at': '2026-12-15T09:00:00Z',
      'archived_at': null,
      'participants': [
        {'participant_id': 8, 'participant_type': 'employee', 'app_user_id': 1, 'client_contact_id': null, 'client_portal_user_id': null, 'participant_role': 'manager', 'joined_at': '2026-12-15T09:00:00Z', 'left_at': null},
        {'participant_id': 9, 'participant_type': 'client_contact', 'app_user_id': null, 'client_contact_id': 21, 'client_portal_user_id': null, 'participant_role': 'member', 'joined_at': '2026-12-15T09:00:00Z', 'left_at': null},
      ],
      'contexts': [],
    },
  ],
  '/communications/rooms/1/messages': [
    {'message_id': 11, 'room_id': 1, 'sender_type': 'employee', 'sender_id': 4, 'message_type': 'text', 'body': 'صباح الخير، البوست جاهز للمراجعة.', 'created_at': '2026-12-19T07:10:00Z', 'deleted_at': null},
    {'message_id': 12, 'room_id': 1, 'sender_type': 'employee', 'sender_id': 1, 'message_type': 'text', 'body': 'شكراً، هبص عليه وأرد عليك.', 'created_at': '2026-12-19T07:14:00Z', 'deleted_at': null},
    {'message_id': 13, 'room_id': 1, 'sender_type': 'employee', 'sender_id': 4, 'message_type': 'text', 'body': 'الفيديو كمان اترفع على الدرايف: https://drive.example/eid-reel', 'created_at': '2026-12-19T07:20:00Z', 'deleted_at': null},
  ],
  '/communications/notifications': [
    {'notification_id': 71, 'notification_type': 'room_message', 'message': 'رسالة جديدة في فريق ميديجلو', 'room_id': 2, 'session_id': null, 'created_at': '2026-12-19T18:20:00Z', 'read_at': null},
    {'notification_id': 70, 'notification_type': 'session_started', 'message': 'اجتماع بدأ في THE CREPE COMPANY', 'room_id': 4, 'session_id': 9, 'created_at': '2026-12-19T17:00:00Z', 'read_at': null},
    {'notification_id': 69, 'notification_type': 'room_created', 'message': 'محادثة جديدة: فريق ميديجلو', 'room_id': 2, 'session_id': null, 'created_at': '2026-12-19T09:00:00Z', 'read_at': '2026-12-19T09:05:00Z'},
  ],
  '/communications/rooms/archived': [
    {'room_id': 8, 'room_type': 'group', 'title': 'حملة رمضان ٢٠٢٦', 'created_by_user_id': 1, 'created_at': '2026-11-02T09:00:00Z', 'archived_at': '2026-12-01T10:00:00Z', 'participants': [], 'contexts': []},
  ],
  '/communications/policies': [
    {'policy_id': 3, 'scope': {'scope_type': 'company'}, 'current_version': 4, 'updated_at': '2026-12-10T09:00:00Z'},
    {'policy_id': 4, 'scope': {'scope_type': 'department', 'department_id': 2}, 'current_version': 1, 'updated_at': '2026-12-12T09:00:00Z'},
    {'policy_id': 5, 'scope': {'scope_type': 'client', 'client_id': 7}, 'current_version': 2, 'updated_at': '2026-12-14T09:00:00Z'},
  ],
  '/internal/employees': {
    'items': [
      {'user_id': 1, 'name': 'هشام غازي', 'department_id': 1, 'is_active': true},
      {'user_id': 4, 'name': 'ألاء', 'department_id': 2, 'is_active': true},
      {'user_id': 6, 'name': 'مصطفى غازي', 'department_id': 2, 'is_active': true},
      {'user_id': 7, 'name': 'بسنت', 'department_id': 3, 'is_active': true},
      {'user_id': 8, 'name': 'تقى', 'department_id': 3, 'is_active': true},
    ],
  },
  '/departments': [
    {'department_id': 1, 'department_name': 'الإدارة', 'status': 'active'},
    {'department_id': 2, 'department_name': 'ميديجلو', 'status': 'active'},
    {'department_id': 3, 'department_name': 'السوشيال ميديا', 'status': 'active'},
  ],
  // The live registry's five codes and the server's own names for them. The
  // two that used to be missing here are the ones the page drew wrongly on
  // real data: a fixture of three codes could never catch it.
  '/communications/providers': [
    {'provider_code': 'google_meet', 'provider_name': 'Google Meet', 'is_native': false, 'is_enabled': false},
    {'provider_code': 'jitsi', 'provider_name': 'Jitsi Meet', 'is_native': false, 'is_enabled': true},
    {'provider_code': 'microsoft_teams', 'provider_name': 'Microsoft Teams', 'is_native': false, 'is_enabled': false},
    {'provider_code': 'native', 'provider_name': 'G-Empire Native', 'is_native': true, 'is_enabled': true},
    {'provider_code': 'zoom', 'provider_name': 'Zoom', 'is_native': false, 'is_enabled': false},
  ],
};

/// These frames were cut in Arabic, and they still are: the program's default
/// is English now, so a golden test states the language it draws instead of
/// inheriting it. (An English set of frames is outstanding work.)
Widget _app(PageApi api, AppState state, String route) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: workspaceTheme(true),
  home: Scaffold(
    body: DesktopWorkspace(app: state, initialRoute: route, prefs: _arabicPrefs),
  ),
);

/// Loaded once, before the tests run, because the workspace reads the choice
/// when it is built: an unawaited load would race the first frame.
late final DisplayPrefs _arabicPrefs;

Future<AppState> _stateFor(WidgetTester tester) async {
  final state = AppState();
  state.seed(userName: 'هشام غازي', online: true, lastSync: DateTime(2026, 12, 19, 21, 2));
  state.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
  state.pageApi = PageApi(app: state, transport: _FixtureTransport(_fixtures));
  addTearDown(state.dispose);
  return state;
}

Future<void> _open(WidgetTester tester, String route) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final state = await _stateFor(tester);
  await tester.pumpWidget(_app(state.pageApi!, state, route));
  await tester.pumpAndSettle();
}

void main() {
  // The communication center draws a sync stamp from the clock. Pinned, so a
  // golden here is true tomorrow as well as in the minute it was cut.
  setUp(() {
    communicationClock = () => DateTime(2026, 12, 20, 3, 0);
  });
  tearDown(() {
    communicationClock = DateTime.now;
  });

  setUpAll(() async {
    final store = _GoldenStore()..map['settings.display.arabic'] = '1';
    _arabicPrefs = DisplayPrefs(store: store);
    await _arabicPrefs.load();
  });

  setUpAll(() async {
    await (FontLoader('Cairo')..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'))).load();
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (sdk != null) {
      final latin = File('$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
      if (latin.existsSync()) {
        await (FontLoader('Segoe UI')..addFont(
              Future.value(ByteData.sublistView(latin.readAsBytesSync())),
            ))
            .load();
      }
      final material = File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (material.existsSync()) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(material.readAsBytesSync())),
            ))
            .load();
      }
    }
  });

  testWidgets('the rail now carries the whole communication group', (tester) async {
    await _open(tester, '/communications/mail');
    // Groups start closed; opening the communication group is what shows the
    // six destinations the desktop used to hide.
    await tester.tap(find.text('التواصل').first);
    await tester.pumpAndSettle();
    expect(find.text('مركز التواصل'), findsWidgets);
    expect(find.text('البريد الداخلي'), findsWidgets);
    expect(find.text('المحادثات المؤرشفة'), findsWidgets);
    expect(find.text('سياسات التواصل'), findsWidgets);
    expect(find.text('مزودو الاجتماعات'), findsWidgets);
  });

  testWidgets('internal mail: folders, list, an open thread', (tester) async {
    await _open(tester, '/communications/mail');
    expect(find.byType(InternalMailPage), findsOneWidget);
    await tester.tap(find.text('ألاء').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_mail.png'),
    );
  });

  testWidgets('internal mail: the compose window with a recipient picked', (tester) async {
    await _open(tester, '/communications/mail');
    expect(find.text('اختار رسالة لقراءتها.'), findsOneWidget);
    await tester.tap(find.text('إنشاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('مصطفى غازي').last);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_mail_compose.png'),
    );
  });

  testWidgets('internal mail: Trash carries the retention warning', (tester) async {
    await _open(tester, '/communications/mail');
    await tester.tap(find.text('سلة المحذوفات'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_mail_trash.png'),
    );
  });

  testWidgets('communication center: six capabilities', (tester) async {
    await _open(tester, '/communications');
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_center.png'),
    );
  });

  testWidgets('communication center: a conversation open', (tester) async {
    await _open(tester, '/communications');
    await tester.ensureVisible(find.text('ألاء').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ألاء').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ألاء').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_center_room.png'),
    );
  });

  testWidgets('communication center: a card opens the new panel', (tester) async {
    await _open(tester, '/communications');
    // The web's cards are buttons: clicking one opens an inline panel under
    // the cards, titled جديد plus the card's name.
    await tester.tap(find.text('دردشة الموظفين'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start chat'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_center_new.png'),
    );
  });

  testWidgets('communication center: the meeting block carries provider and type', (tester) async {
    await _open(tester, '/communications');
    await tester.ensureVisible(find.text('فريق ميديجلو').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('فريق ميديجلو').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_center_meeting.png'),
    );
  });

  testWidgets('communication notifications', (tester) async {
    await _open(tester, '/communications/notifications');
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_notifications.png'),
    );
  });

  testWidgets('archived rooms', (tester) async {
    await _open(tester, '/communications/archived');
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_archived.png'),
    );
  });

  testWidgets('communication policies', (tester) async {
    await _open(tester, '/communications/policies');
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_policies.png'),
    );
  });

  testWidgets('meeting providers', (tester) async {
    await _open(tester, '/communications/providers');
    await expectLater(
      find.byType(DesktopWorkspace),
      matchesGoldenFile('goldens/comm_providers.png'),
    );
  });
}

class _GoldenStore implements KeyValueStore {
  final Map<String, String> map = {};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}
