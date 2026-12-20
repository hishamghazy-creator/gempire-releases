// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../shell/desktop_shell.dart';
import 'comm_kit.dart';
import 'comm_models.dart';

/// The four communication destinations that are lists rather than rooms:
/// communication notifications, archived rooms, communication policies and
/// meeting providers. The web has each of them at its own route
/// (`/communications/notifications|archived|policies|providers`), and so does
/// this file: one page per route, each reading the same endpoint.
class CommunicationNotificationsPage extends StatefulWidget {
  const CommunicationNotificationsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<CommunicationNotificationsPage> createState() => _CommunicationNotificationsPageState();
}

class _CommunicationNotificationsPageState extends State<CommunicationNotificationsPage> {
  List<CommNotification> _items = const [];
  bool _loading = true;
  bool _busy = false;
  String? _note;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get('/communications/notifications');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _items = CommNotification.listFromJson(result.json);
        _note = null;
      } else {
        _note = _failureText(result, _arabic);
      }
    });
  }

  Future<void> _markRead(int notificationId) async {
    setState(() => _busy = true);
    final result = await widget.api.post('/communications/notifications/$notificationId/read');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failureText(result, _arabic);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((n) => n.unread).length;
    return CommListScaffold(
      eyebrow: _t('التواصل', 'Communication'),
      title: _t('إشعارات التواصل', 'Communication notifications'),
      subtitle: _t(
        'اللي مركز التواصل طلّعه بس: محادثة، جلسة، أو رسالة.',
        'Only what the communication center raised: a room, a session, a message.',
      ),
      trailing: [
        CommChip(_t('$unread غير مقروء', '$unread unread'), tone: unread > 0 ? CommTone.accent : CommTone.neutral),
        CommIconButton(
          icon: Icons.refresh,
          tooltip: _t('تحديث', 'Refresh'),
          onPressed: _loading ? null : _load,
        ),
      ],
      note: _note,
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: DesktopTokens.accent))
          : _items.isEmpty
          ? CommEmpty(
              eyebrow: _t('لسه مفيش', 'Nothing yet'),
              title: _t('مفيش إشعارات تواصل', 'No communication notifications'),
              description: _t('أي محادثة أو جلسة أو رسالة محتاجة منك هتظهر هنا.', 'A room, a session or a message that needs you appears here.'),
              icon: Icons.notifications_none,
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const Divider(height: 1, color: DesktopTokens.hairline),
              itemBuilder: (context, index) {
                final item = _items[index];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsetsDirectional.only(end: 10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: item.unread ? DesktopTokens.accent : DesktopTokens.hairline,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          item.message ?? '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: DesktopTokens.ink,
                            fontSize: 12.5,
                            fontWeight: item.unread ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (item.roomId != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: CommChip(_t('محادثة ${commRef(item.roomId!)}', 'Room ${commRef(item.roomId!)}'), tone: CommTone.neutral),
                        ),
                      Text(
                        commWhen(item.createdAt, arabic: _arabic),
                        style: const TextStyle(color: DesktopTokens.meta, fontSize: 11),
                      ),
                      const SizedBox(width: 10),
                      if (item.unread)
                        TextButton(
                          onPressed: _busy ? null : () => _markRead(item.notificationId),
                          child: Text(_t('علّمه مقروء', 'Mark read'), style: const TextStyle(fontSize: 11.5)),
                        )
                      else
                        CommChip(_t('مقروء', 'Read'), tone: CommTone.ok),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class ArchivedRoomsPage extends StatefulWidget {
  const ArchivedRoomsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<ArchivedRoomsPage> createState() => _ArchivedRoomsPageState();
}

class _ArchivedRoomsPageState extends State<ArchivedRoomsPage> {
  List<CommRoom> _rooms = const [];
  bool _loading = true;
  bool _busy = false;
  String? _note;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get('/communications/rooms/archived');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _rooms = CommRoom.listFromJson(result.json);
        _note = null;
      } else {
        _note = _failureText(result, _arabic);
      }
    });
  }

  Future<void> _restore(int roomId) async {
    setState(() => _busy = true);
    final result = await widget.api.post('/communications/rooms/$roomId/restore');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failureText(result, _arabic);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return CommListScaffold(
      eyebrow: _t('التواصل', 'Communication'),
      title: _t('المحادثات المؤرشفة', 'Archived rooms'),
      subtitle: _t(
        'محادثات اتشالت من القايمة. رجّع واحدة وترجع مكانها.',
        'Rooms taken out of the list. Restore one and it comes back where it was.',
      ),
      trailing: [
        CommChip('${_rooms.length}', tone: CommTone.neutral),
        CommIconButton(
          icon: Icons.refresh,
          tooltip: _t('تحديث', 'Refresh'),
          onPressed: _loading ? null : _load,
        ),
      ],
      note: _note,
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: DesktopTokens.accent))
          : _rooms.isEmpty
          ? CommEmpty(
              eyebrow: _t('مفيش مؤرشف', 'Nothing archived'),
              title: _t('مفيش محادثات مؤرشفة', 'No archived rooms'),
              description: _t('المحادثة اللي بتأرشفها تظهر هنا وتقدر ترجّعها.', 'A room you archive appears here and can be restored.'),
              icon: Icons.archive_outlined,
            )
          // The web's table: الغرفة | النوع | مؤرشف, the room type raw, the
          // archived stamp with its time of day, and استعادة at the end.
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CommTableRow(
                    header: true,
                    cells: [
                      CommCell(_t('الغرفة', 'Room'), head: true),
                      CommCell(_t('النوع', 'Type'), width: 110, head: true),
                      CommCell(_t('مؤرشف', 'Archived'), width: 240, head: true),
                      const SizedBox(width: 110),
                    ],
                  ),
                  for (final room in _rooms)
                    CommTableRow(
                      cells: [
                        CommCell(
                          room.title?.trim().isNotEmpty == true ? room.title! : commRef(room.roomId),
                          strong: true,
                        ),
                        CommCell(room.roomType, width: 110, color: DesktopTokens.secondary),
                        CommCell(commStamp(room.archivedAt, arabic: _arabic), width: 240, color: DesktopTokens.meta),
                        SizedBox(
                          width: 110,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: DesktopTokens.ink,
                                side: const BorderSide(color: DesktopTokens.hairline),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                textStyle: commTextStyle(context, size: 11.5, weight: FontWeight.w600),
                              ),
                              onPressed: _busy ? null : () => _restore(room.roomId),
                              child: Text(_t('استعادة', 'Restore')),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}

class CommunicationPoliciesPage extends StatefulWidget {
  const CommunicationPoliciesPage({super.key, required this.api});

  final PageApi api;

  @override
  State<CommunicationPoliciesPage> createState() => _CommunicationPoliciesPageState();
}

class _CommunicationPoliciesPageState extends State<CommunicationPoliciesPage> {
  List<CommPolicySummary> _items = const [];
  bool _loading = true;
  bool _noPermission = false;
  String? _note;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get('/communications/policies');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _items = CommPolicySummary.listFromJson(result.json);
        _note = null;
        _noPermission = false;
      } else if (result.status == 403) {
        _noPermission = true;
        _note = null;
      } else {
        _note = _failureText(result, _arabic);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return CommListScaffold(
      eyebrow: _t('التواصل', 'Communication'),
      title: _t('سياسات التواصل', 'Communication policies'),
      subtitle: _t(
        'أنهي نطاق عليه سياسة، ونسختها الحالية، وآخر تعديل امتى.',
        'Which scope has a policy, its current version, and when it last changed.',
      ),
      trailing: [
        ..._siblingLinks(context, const [
          (label: 'مزودو الاجتماعات', route: '/communications/providers'),
          (label: 'عدّلها', route: '/control-panel/communication'),
        ]),
        CommIconButton(
          icon: Icons.refresh,
          tooltip: _t('تحديث', 'Refresh'),
          onPressed: _loading ? null : _load,
        ),
      ],
      note: _note,
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: DesktopTokens.accent))
          : _noPermission
          ? CommEmpty(
              eyebrow: _t('مش لحضرتك', 'Not for you'),
              title: _t('الصفحة دي محتاجة صلاحية التواصل', 'This page needs the communication permission'),
              description: _t(
                'السيرفر هو اللي بيحدد مين يقرا سياسات التواصل. اطلب الصلاحية وهتفتح هنا.',
                'The backend decides who may read the communication policies. Ask for the permission and it opens here.',
              ),
              icon: Icons.lock_outline,
            )
          : _items.isEmpty
          ? CommEmpty(
              eyebrow: _t('لسه مفيش', 'Nothing yet'),
              title: _t('مفيش سياسات تواصل', 'No communication policies'),
              description: _t('من غير سياسة على نطاق، بيطبق الافتراضي بتاع الشركة.', 'With no policy on a scope, the company default applies.'),
              icon: Icons.policy_outlined,
            )
          // The web's own table: #, the raw scope, the target, the version as
          // a number, and when it last changed. The scope used to be
          // translated and the version read "نسخة 1".
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CommTableRow(
                    header: true,
                    cells: [
                      CommCell('#', width: 44, head: true),
                      CommCell(_t('النطاق', 'Scope'), width: 210, head: true),
                      CommCell(_t('الهدف', 'Target'), head: true),
                      CommCell(_t('الإصدار', 'Version'), width: 80, head: true),
                      CommCell(_t('آخر تعديل', 'Last changed'), width: 220, head: true),
                    ],
                  ),
                  for (final policy in _items)
                    CommTableRow(
                      cells: [
                        CommCell(commRef(policy.policyId), width: 44, color: DesktopTokens.meta),
                        CommCell(policy.scopeType, width: 210),
                        CommCell(policy.target, color: DesktopTokens.secondary),
                        CommCell('${policy.currentVersion}', width: 80, color: DesktopTokens.accent, strong: true),
                        CommCell(commStamp(policy.updatedAt, arabic: _arabic), width: 220, color: DesktopTokens.meta),
                      ],
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
                    child: Text(
                      _t('${_items.length} سياسة', '${_items.length} policies'),
                      style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Text(
                      _t(
                        'السياسات بتتعمل وتتنسخ من لوحة تحكم التواصل؛ الصفحة دي بتعرضها.',
                        'Policies are created and versioned on the communication control panel; this page lists them.',
                      ),
                      style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class MeetingProvidersPage extends StatefulWidget {
  const MeetingProvidersPage({super.key, required this.api});

  final PageApi api;

  @override
  State<MeetingProvidersPage> createState() => _MeetingProvidersPageState();
}

class _MeetingProvidersPageState extends State<MeetingProvidersPage> {
  List<CommProvider> _items = const [];
  bool _loading = true;
  String? _note;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get('/communications/providers');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _items = CommProvider.listFromJson(result.json);
        _note = null;
      } else {
        _note = _failureText(result, _arabic);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _items.where((p) => p.isEnabled).length;
    return CommListScaffold(
      eyebrow: _t('التواصل', 'Communication'),
      title: _t('مزوّدو الاجتماعات', 'Meeting providers'),
      subtitle: _t(
        'المزوّدين اللي غرفة الاجتماع بتفتح عليهم، ومين منهم شغال.',
        'The providers a meeting room can open on, and which ones are switched on.',
      ),
      trailing: [
        ..._siblingLinks(context, const [
          (label: 'سياسات التواصل', route: '/communications/policies'),
          (label: 'شغّلهم', route: '/control-panel/communication'),
        ]),
        CommIconButton(
          icon: Icons.refresh,
          tooltip: _t('تحديث', 'Refresh'),
          onPressed: _loading ? null : _load,
        ),
      ],
      note: _note,
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: DesktopTokens.accent))
          : _items.isEmpty
          ? CommEmpty(
              eyebrow: _t('لسه مفيش', 'Nothing yet'),
              title: _t('مفيش مزوّدين اجتماعات', 'No meeting providers'),
              description: _t('غرف الاجتماع بترجع للغرفة المدمجة.', 'Meeting rooms fall back to the built-in room.'),
              icon: Icons.videocam_off_outlined,
            )
          // The web's four columns, in its order: the registry code, the
          // server's name, whether it is built in, and whether it is on. The
          // code used to live in a tooltip and is_native was dropped.
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CommTableRow(
                    header: true,
                    cells: [
                      CommCell(_t('الكود', 'Code'), width: 140, head: true),
                      CommCell(_t('المزوّد', 'Provider'), head: true),
                      CommCell(_t('مدمج', 'Built in'), width: 96, head: true),
                      CommCell(_t('شغال', 'On'), width: 96, head: true),
                    ],
                  ),
                  for (final provider in _items)
                    CommTableRow(
                      cells: [
                        CommCell(provider.providerCode, width: 140, color: DesktopTokens.meta),
                        CommCell(provider.providerName, strong: true),
                        CommCell(
                          provider.isNative ? _t('نعم', 'Yes') : '—',
                          width: 96,
                          color: DesktopTokens.secondary,
                        ),
                        CommCell(
                          provider.isEnabled ? _t('شغال', 'On') : _t('مقفول', 'Off'),
                          width: 96,
                          strong: provider.isEnabled,
                          color: provider.isEnabled ? DesktopTokens.accent : DesktopTokens.meta,
                        ),
                      ],
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
                    child: Text(
                      _t(
                        '${_items.length} مزوّدين · $enabled شغّالين',
                        '${_items.length} providers · $enabled on',
                      ),
                      style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Text(
                      _t(
                        'المسؤول التقني بس هو اللي يشغّل أو يقفل مزود، من لوحة تحكم التواصل.',
                        'Only a technical administrator can switch a provider on or off, on the communication control panel.',
                      ),
                      style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// The frame the four list pages share: the heading, the hairline, and one
/// scrolling panel. Kept here so the four cannot drift apart.
class CommListScaffold extends StatelessWidget {
  const CommListScaffold({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.child,
    required this.trailing,
    this.note,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;
  final List<Widget> trailing;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(38, 30, 38, 14),
        child: CommHeading(
          eyebrow: eyebrow,
          title: title,
          subtitle: subtitle,
          trailing: trailing,
        ),
      ),
      const Divider(height: 1, color: DesktopTokens.hairline),
      if (note != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(38, 12, 38, 0),
          child: Text(note!, style: const TextStyle(color: DesktopTokens.warning, fontSize: 12)),
        ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(30, 14, 30, 22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: DesktopTokens.column,
              border: Border.all(color: DesktopTokens.hairline),
              borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
            ),
            child: child,
          ),
        ),
      ),
    ],
  );
}

String _failureText(ApiResult result, bool arabic) => switch (result.kind) {
  ApiResultKind.locked => arabic ? 'البرنامج مقفول. افتحه بالرقم السري الأول.' : 'The app is locked. Open it with the PIN first.',
  ApiResultKind.offline => arabic ? 'مفيش اتصال بالسيرفر.' : 'No connection to the server.',
  ApiResultKind.unauthorized => arabic ? 'الجلسة انتهت. سجّل الدخول تاني.' : 'The session ended. Sign in again.',
  ApiResultKind.failed => arabic
      ? 'السيرفر رفض الطلب (${result.status ?? '؟'}).'
      : 'The server refused (${result.status ?? '?'}).',
  _ => arabic ? 'مقدرناش نقرا الصفحة دلوقتي.' : 'This page could not be read just now.',
};

/// The links the web puts in the same header: the two halves of one setting sit
/// next to each other instead of being reachable only through the rail.
List<Widget> _siblingLinks(BuildContext context, List<({String label, String route})> links) {
  final shell = ShellNavigator.maybeOf(context);
  if (shell == null) return const [];
  return [
    for (final link in links)
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: DesktopTokens.secondary,
            side: const BorderSide(color: DesktopTokens.hairline),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            textStyle: commTextStyle(context, size: 11.5, weight: FontWeight.w600),
          ),
          onPressed: () => shell.open(link.route),
          child: Text(link.label),
        ),
      ),
  ];
}
