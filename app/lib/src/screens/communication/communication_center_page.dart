// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../offline/offline_notice.dart';
import 'comm_kit.dart';
import 'comm_models.dart';

/// The Communication Center on the desktop: the same six capabilities the web
/// draws at `/communications` -- employee chat, group chat, meeting room, client
/// chat, client group chat, client meeting room -- over the same rooms,
/// messages, sessions and provider registry.
///
/// A room is read, written, created, archived and restored here. A meeting
/// starts and ends here. Two things the web has that this cannot: a permanent
/// delete (the page seam sends GET and POST only, and the route is DELETE), and
/// an embedded video call (the desktop has no browser frame; the session's
/// provider room name is shown so it can be opened where the provider runs).
class CommunicationCenterPage extends StatefulWidget {
  const CommunicationCenterPage({
    super.key,
    required this.api,
    this.onUnauthorized,
    this.currentUserId,
  });

  final PageApi api;
  final VoidCallback? onUnauthorized;

  /// The signed-in employee, so a direct conversation is named after the other
  /// person rather than after the pair, the way the web names it.
  final int? currentUserId;

  @override
  State<CommunicationCenterPage> createState() => _CommunicationCenterPageState();
}

class _CommunicationCenterPageState extends State<CommunicationCenterPage> {
  List<CommRoom> _rooms = const [];
  List<CommRoom> _archived = const [];
  List<CommProvider> _providers = const [];
  List<CommMessage> _messages = const [];
  List<MailDirectoryEntry> _directory = const [];

  /// The employee names this page can put on a room. Loaded once, because a
  /// room that says "Employee #4" instead of a name is a room nobody trusts.
  List<MailDirectoryEntry> _people = const [];

  int? _selectedRoomId;
  String _card = '';
  bool _showArchived = false;
  bool _loading = true;
  bool _busy = false;
  bool _creating = false;
  String? _note;
  String? _notice;

  final _draft = TextEditingController();
  final _attachUrl = TextEditingController();
  final _newTitle = TextEditingController();
  final _peopleSearch = TextEditingController();
  final _participants = <MailDirectoryEntry>[];
  String _newType = 'direct';

  String _meetingType = 'video';
  String _providerCode = '';
  Map<String, dynamic>? _session;

  int _revision = 0;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    _attachUrl.dispose();
    _newTitle.dispose();
    _peopleSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final revision = ++_revision;
    setState(() => _loading = true);
    final rooms = await widget.api.get('/communications/rooms');
    final providers = await widget.api.get(
      '/communications/providers',
      query: {'only_enabled': 'true'},
    );
    final archived = _showArchived
        ? await widget.api.get('/communications/rooms/archived')
        : const ApiResult.ok(<dynamic>[]);
    final people = _people.isEmpty
        ? await widget.api.get('/internal/mail/directory', query: {'limit': '200'})
        : const ApiResult.ok(<dynamic>[]);
    if (!mounted || revision != _revision) return;
    if (rooms.kind == ApiResultKind.unauthorized) widget.onUnauthorized?.call();
    setState(() {
      _loading = false;
      if (rooms.kind == ApiResultKind.ok) {
        _rooms = CommRoom.listFromJson(rooms.json);
        _note = null;
      } else {
        _note = _failure(rooms);
      }
      if (providers.kind == ApiResultKind.ok) {
        _providers = CommProvider.listFromJson(providers.json);
        if (_providers.isNotEmpty && !_providers.any((p) => p.providerCode == _providerCode)) {
          _providerCode = _providers.first.providerCode;
        }
      }
      if (archived.kind == ApiResultKind.ok) _archived = CommRoom.listFromJson(archived.json);
      if (people.kind == ApiResultKind.ok && _people.isEmpty) {
        _people = MailDirectoryEntry.listFromJson(people.json);
      }
    });
    final roomId = _selectedRoomId;
    if (roomId != null) await _loadMessages(roomId);
  }

  String _failure(ApiResult result) => switch (result.kind) {
    ApiResultKind.locked => _t('البرنامج مقفول. افتحه بالرقم السري الأول.', 'The app is locked. Open it with the PIN first.'),
    ApiResultKind.offline => _t('مفيش اتصال بالسيرفر. المحادثات بتيجي من السيرفر.', 'No connection. Conversations are read from the server.'),
    ApiResultKind.unauthorized => _t('الجلسة انتهت. سجّل الدخول تاني.', 'The session ended. Sign in again.'),
    ApiResultKind.failed => _t('السيرفر رفض (${result.status ?? '؟'}).', 'The server refused (${result.status ?? '?'}).'),
    _ => _t('مقدرناش نقرا المحادثات دلوقتي.', 'Conversations could not be read just now.'),
  };

  Future<void> _loadMessages(int roomId) async {
    final result = await widget.api.get(
      '/communications/rooms/$roomId/messages',
      query: {'limit': '50'},
    );
    if (!mounted) return;
    setState(() {
      if (result.kind == ApiResultKind.ok) {
        _messages = CommMessage.listFromJson(result.json);
      } else {
        _messages = const [];
        _note = _failure(result);
      }
    });
    // Reading a room marks it read up to its newest message, as the web does.
    if (_messages.isNotEmpty) {
      await widget.api.post(
        '/communications/rooms/$roomId/read',
        body: {'last_read_message_id': _messages.last.messageId},
      );
    }
  }

  Future<void> _selectRoom(int roomId) async {
    setState(() {
      _selectedRoomId = roomId;
      _messages = const [];
      _session = null;
    });
    await _loadMessages(roomId);
  }

  Future<void> _send() async {
    final roomId = _selectedRoomId;
    final body = _draft.text.trim();
    if (roomId == null || (body.isEmpty && _attachUrl.text.trim().isEmpty) || _busy) return;
    setState(() => _busy = true);
    final result = await widget.api.post(
      '/communications/rooms/$roomId/messages',
      body: {
        'body': body.isEmpty ? _attachUrl.text.trim() : body,
        'client_message_id': DateTime.now().microsecondsSinceEpoch.toString(),
      },
    );
    if (!mounted) return;
    if (result.kind != ApiResultKind.ok) {
      setState(() {
        _busy = false;
        _note = _failure(result);
      });
      return;
    }
    final sent = CommMessage.fromJson(result.json);
    final link = _attachUrl.text.trim();
    if (sent != null && link.isNotEmpty) {
      final name = link.split('/').where((part) => part.isNotEmpty).lastOrNull ?? 'link';
      await widget.api.post(
        '/communications/rooms/$roomId/messages/${sent.messageId}/attachments',
        body: {
          'original_filename': name,
          'mime_type': 'application/octet-stream',
          'size_bytes': 0,
          'storage_reference': link,
        },
      );
    }
    if (!mounted) return;
    _draft.clear();
    _attachUrl.clear();
    setState(() {
      _busy = false;
      _notice = _t('اتبعتت', 'Sent');
    });
    await _loadMessages(roomId);
  }

  Future<void> _createRoom() async {
    final title = _newTitle.text.trim();
    if (_participants.isEmpty || _creating) return;
    setState(() => _creating = true);
    final result = await widget.api.post(
      '/communications/rooms',
      body: {
        'room_type': _newType,
        'title': title.isEmpty ? null : title,
        'participants': [
          for (final person in _participants)
            {'identity_type': 'employee', 'identity_id': person.userId, 'participant_role': 'member'},
        ],
      },
    );
    if (!mounted) return;
    if (result.kind != ApiResultKind.ok) {
      setState(() {
        _creating = false;
        _note = _failure(result);
      });
      return;
    }
    final room = CommRoom.fromJson(result.json);
    setState(() {
      _creating = false;
      _participants.clear();
      _newTitle.clear();
      _peopleSearch.clear();
      _directory = const [];
      _notice = _t('اتعملت المحادثة', 'Conversation created');
    });
    await _load();
    if (room != null) await _selectRoom(room.roomId);
  }

  Future<void> _archiveRoom(int roomId, {required bool restore}) async {
    setState(() => _busy = true);
    final result = await widget.api.post(
      '/communications/rooms/$roomId/${restore ? 'restore' : 'archive'}',
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
      _notice = result.kind == ApiResultKind.ok
          ? (restore ? _t('رجعت المحادثة', 'Conversation restored') : _t('اتأرشفت المحادثة', 'Conversation archived'))
          : null;
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _startMeeting(int roomId) async {
    if (_providerCode.isEmpty) return;
    setState(() => _busy = true);
    final result = await widget.api.post(
      '/communications/rooms/$roomId/sessions',
      body: {'session_type': _meetingType, 'provider_code': _providerCode},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind == ApiResultKind.ok) {
        _session = result.json is Map ? Map<String, dynamic>.from(result.json as Map) : null;
      } else {
        _note = _failure(result);
      }
    });
  }

  Future<void> _endMeeting() async {
    final sessionId = _session?['session_id'];
    if (sessionId is! int) return;
    setState(() => _busy = true);
    final result = await widget.api.post('/communications/sessions/$sessionId/end');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind == ApiResultKind.ok) {
        _session = null;
        _notice = _t('الاجتماع خلص', 'Meeting ended');
      } else {
        _note = _failure(result);
      }
    });
  }

  Future<void> _searchPeople(String query) async {
    final result = await widget.api.get(
      '/internal/mail/directory',
      query: {'limit': '8', if (query.trim().isNotEmpty) 'search': query.trim()},
    );
    if (!mounted) return;
    setState(() {
      _directory = result.kind == ApiResultKind.ok
          ? MailDirectoryEntry.listFromJson(result.json)
          : const [];
    });
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final rooms = _filteredRooms();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(38, 30, 38, 12),
          child: CommHeading(
            eyebrow: _t('التواصل', 'Communication'),
            title: _t('مركز التواصل', 'Communication Center'),
            subtitle: _t(
              'محادثات بين الموظفين وبين الشركة والعملاء، واجتماعات، كلها على الصلاحيات اللي انت عليها.',
              'Chat between employees and with clients, plus meetings, all scoped to who you may reach.',
            ),
            trailing: [
              CommIconButton(
                icon: Icons.archive_outlined,
                tooltip: _t('المؤرشف', 'Archived'),
                selected: _showArchived,
                onPressed: () {
                  setState(() => _showArchived = !_showArchived);
                  _load();
                },
              ),
              CommIconButton(
                icon: Icons.refresh,
                tooltip: _t('تحديث', 'Refresh'),
                onPressed: _loading ? null : () => _load(),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: DesktopTokens.hairline),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(38, 16, 38, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_note != null) _banner(_note!, DesktopTokens.warning),
                if (_notice != null) _banner(_notice!, DesktopTokens.accent),
                _domainSection(
                  _t('الاتصال الداخلي', 'Internal communication'),
                  _t('بين موظفي G-Empire', 'Between G-Empire employees'),
                  [
                    _cardSpec('employee-chat', _t('دردشة الموظفين', 'Employee Chat'),
                        _t('محادثة فردية حقيقية مع موظف مصرَّح له.', 'A one-to-one conversation with a permitted employee'),
                        _roomCount((r) => r.isDirect && r.employeeOnly, context)),
                    _cardSpec('group-chat', _t('دردشة جماعية', 'Group Chat'),
                        _t('موظفون و/أو أقسام كاملة في محادثة واحدة.', 'Employees or whole departments in one conversation'),
                        _groupCount(context)),
                    _cardSpec('meeting', _t('غرفة الاجتماعات', 'Meeting Room'),
                        _t('اجتماعات فيديو/صوت حقيقية، مدمجة في نظام ERP.', 'Real video/audio meetings, embedded in the ERP.'),
                        _providerCount(context)),
                  ],
                ),
                const SizedBox(height: 16),
                _domainSection(
                  _t('التواصل مع العميل', 'Client communication'),
                  _t('بين G-Empire والعملاء', 'Between G-Empire and clients'),
                  [
                    _cardSpec('client-chat', _t('محادثة العميل', 'Client Chat'),
                        _t('محادثة مباشرة مع جهة اتصال عميل — العملاء المصرّح لك بهم فقط.', 'A direct conversation with a client contact'),
                        _roomCount((r) => r.isDirect && r.hasClient, context)),
                    _cardSpec('client-group-chat', _t('دردشة جماعية مع العميل', 'Client Group Chat'),
                        _t('عدة موظفين ومشاركين من العملاء معًا.', 'Employees and client contacts together'),
                        _roomCount((r) => r.roomType == 'mixed' || r.roomType == 'client', context)),
                    _cardSpec('client-meeting', _t('غرفة اجتماعات العميل', 'Client Meeting Room'),
                        _t('اجتماعات حقيقية مع مشاركين معتمدين من العميل.', 'Real meetings with authorized client participants.'),
                        _providerCount(context)),
                  ],
                ),
                const SizedBox(height: 18),
                _createPanel(),
                if (_showArchived) ...[
                  const SizedBox(height: 18),
                  _archivedPanel(),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 430,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 262, child: _roomList(rooms)),
                      const SizedBox(width: 14),
                      Expanded(child: _roomPanel()),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _banner(String text, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12.5))),
          CommIconButton(
            icon: Icons.close,
            tooltip: _t('اقفل', 'Close'),
            onPressed: () => setState(() {
              _note = null;
              _notice = null;
            }),
          ),
        ],
      ),
    ),
  );

  int _countRooms(bool Function(CommRoom) test) => _rooms.where(test).length;

  /// The web prints the count with its unit ("1 محادثة", "3 مجموعات"); a bare
  /// number makes a person work out what is being counted.
  ///
  /// With no line there is no count to print: a zero would say the company has
  /// no conversations, which is a fact about a list nobody read.
  String _notCounted(BuildContext context) =>
      OfflineScope.isOffline(context) ? '—' : '';

  String _roomCount(bool Function(CommRoom) test, BuildContext context) {
    final unknown = _notCounted(context);
    if (unknown.isNotEmpty) return unknown;
    final n = _countRooms(test);
    final unit = _t(n == 1 ? 'محادثة' : 'محادثات', n == 1 ? 'conversation' : 'conversations');
    return '$n $unit';
  }

  String _groupCount(BuildContext context) {
    final unknown = _notCounted(context);
    if (unknown.isNotEmpty) return unknown;
    final n = _countRooms((r) => r.roomType == 'group');
    return '$n ${_t(n == 1 ? 'مجموعة' : 'مجموعات', n == 1 ? 'group' : 'groups')}';
  }

  String _providerCount(BuildContext context) {
    final unknown = _notCounted(context);
    if (unknown.isNotEmpty) return unknown;
    final n = _providers.length;
    return '$n ${_t(n == 1 ? 'مزوّد متاح' : 'مزوّدين متاحين', n == 1 ? 'provider available' : 'providers available')}';
  }

  ({String code, String title, String subtitle, String count}) _cardSpec(
    String code,
    String title,
    String subtitle,
    String count,
  ) => (code: code, title: title, subtitle: subtitle, count: count);

  Widget _domainSection(String eyebrow, String title, List<({String code, String title, String subtitle, String count})> cards) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: const TextStyle(
              color: DesktopTokens.accent,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              fontVariations: [FontVariation.weight(700)],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: const TextStyle(color: DesktopTokens.ink, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final card in cards) ...[
                if (card.code != cards.first.code) const SizedBox(width: 12),
                Expanded(child: _domainCard(card)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _domainCard(({String code, String title, String subtitle, String count}) card) {
    final active = _card == card.code;
    return Material(
      color: active ? DesktopTokens.raised : DesktopTokens.sunken,
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        onTap: () => setState(() => _card = active ? '' : card.code),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: active ? DesktopTokens.accent : DesktopTokens.hairline),
            borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                card.title,
                style: const TextStyle(color: DesktopTokens.ink, fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 5),
              Text(
                card.subtitle,
                style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5, height: 1.5),
              ),
              const SizedBox(height: 10),
              CommChip(card.count, tone: active ? CommTone.accent : CommTone.neutral),
            ],
          ),
        ),
      ),
    );
  }

  List<CommRoom> _filteredRooms() {
    if (_showArchived) return _archived;
    return switch (_card) {
      'employee-chat' => _rooms.where((r) => r.isDirect && r.employeeOnly).toList(),
      'group-chat' => _rooms.where((r) => r.roomType == 'group').toList(),
      'client-chat' => _rooms.where((r) => r.isDirect && r.hasClient).toList(),
      'client-group-chat' => _rooms.where((r) => r.roomType == 'mixed' || r.roomType == 'client').toList(),
      'meeting' => _rooms.where((r) => r.employeeOnly).toList(),
      'client-meeting' => _rooms.where((r) => r.hasClient).toList(),
      _ => _rooms,
    };
  }

  Widget _roomList(List<CommRoom> rooms) {
    return Container(
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _showArchived ? _t('المحادثات المؤرشفة', 'Archived rooms') : _t('المحادثات', 'Conversations'),
                    style: const TextStyle(color: DesktopTokens.ink, fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                if (OfflineScope.isOnline(context))
                  CommChip('${rooms.length}', tone: CommTone.neutral),
              ],
            ),
          ),
          const Divider(height: 1, color: DesktopTokens.hairline),
          Expanded(
            child: rooms.isEmpty
                ? CommEmpty(
                    eyebrow: _t('مفيش محادثات', 'Nothing here'),
                    title: _showArchived ? _t('مفيش محادثة مؤرشفة', 'No archived rooms') : _t('لسه مفيش محادثات', 'No conversations yet'),
                    description: _t('ابدأ محادثة من الكروت اللي فوق.', 'Start one from the cards above.'),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: rooms.length,
                    itemBuilder: (context, index) {
                      final room = rooms[index];
                      final active = room.roomId == _selectedRoomId;
                      return Material(
                        color: active ? DesktopTokens.raised : Colors.transparent,
                        child: InkWell(
                          onTap: () => _selectRoom(room.roomId),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _roomLabel(room),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: DesktopTokens.ink,
                                          fontSize: 13,
                                          fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (room.archived)
                                      CommChip(_t('مؤرشف', 'Archived'), tone: CommTone.warn),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${_roomTypeLabel(room.roomType)} · ${_participantsLabel(room)}',
                                  style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _roomTypeLabel(String type) => switch (type) {
    'direct' => _t('محادثة مباشرة', 'Direct'),
    'group' => _t('مجموعة', 'Group'),
    'mixed' => _t('موظفين وعملاء', 'Mixed'),
    'client' => _t('عميل', 'Client'),
    _ => type,
  };

  String _participantsLabel(CommRoom room) {
    final count = room.present.length;
    return _t('$count مشارك', '$count participant${count == 1 ? '' : 's'}');
  }

  String _roomLabel(CommRoom room) {
    final title = room.title;
    if (title != null && title.trim().isNotEmpty) return title;
    final others = [
      for (final participant in room.present)
        if (participant.appUserId != widget.currentUserId) participant,
    ];
    if (room.isDirect) {
      final names = others.map(_participantName).toList();
      if (names.isNotEmpty) return names.take(2).join(', ');
    }
    final names = others.map(_participantName).take(3).toList();
    return names.isEmpty ? '${_roomTypeLabel(room.roomType)} ${commRef(room.roomId)}' : names.join(', ');
  }

  String _participantName(CommParticipant participant) {
    if (participant.isEmployee) {
      final id = participant.appUserId;
      final known = _people.where((entry) => entry.userId == id).firstOrNull ??
          _directory.where((entry) => entry.userId == id).firstOrNull;
      if (known != null) return known.name;
      return _t('موظف ${commRef(id ?? '')}', 'Employee ${commRef(id ?? '')}');
    }
    if (participant.clientContactId != null) {
      return _t('جهة اتصال ${commRef(participant.clientContactId!)}', 'Client contact ${commRef(participant.clientContactId!)}');
    }
    return _t('مستخدم عميل ${commRef(participant.clientPortalUserId!)}', 'Client user ${commRef(participant.clientPortalUserId!)}');
  }

  CommRoom? get _selectedRoom => [
    ..._rooms,
    ..._archived,
  ].where((room) => room.roomId == _selectedRoomId).firstOrNull;

  Widget _roomPanel() {
    final room = _selectedRoom;
    return Container(
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: room == null
          ? CommEmpty(
              eyebrow: _t('المحادثة', 'Room view'),
              title: _t('اختار محادثة', 'Select a conversation'),
              description: _t('اختار محادثة من القايمة، أو ابدأ واحدة من الكروت اللي فوق.', 'Pick one on the side, or start a new one above.'),
              icon: Icons.forum_outlined,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _roomTypeLabel(room.roomType),
                              style: const TextStyle(
                                color: DesktopTokens.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _roomLabel(room),
                              style: const TextStyle(color: DesktopTokens.ink, fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                      CommChip(_participantsLabel(room), tone: CommTone.neutral, icon: Icons.group_outlined),
                      const SizedBox(width: 8),
                      if (room.archived)
                        CommIconButton(
                          icon: Icons.unarchive_outlined,
                          tooltip: _t('رجّع المحادثة', 'Restore'),
                          onPressed: _busy ? null : () => _archiveRoom(room.roomId, restore: true),
                        )
                      else
                        CommIconButton(
                          icon: Icons.archive_outlined,
                          tooltip: _t('أرشف المحادثة', 'Archive'),
                          onPressed: _busy ? null : () => _archiveRoom(room.roomId, restore: false),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: DesktopTokens.hairline),
                _meetingStrip(room),
                Expanded(
                  child: _messages.isEmpty
                      ? CommEmpty(
                          eyebrow: _t('مفيش رسائل', 'No messages'),
                          title: _t('لسه مفيش تاريخ للمحادثة', 'No message history yet'),
                          description: _t('ابدأ الكلام من تحت.', 'Start the conversation below.'),
                          icon: Icons.chat_bubble_outline,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) => _messageBubble(_messages[index]),
                        ),
                ),
                const Divider(height: 1, color: DesktopTokens.hairline),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 40,
                        child: CommField(
                          controller: _attachUrl,
                          hint: _t('ارفق لينك ملف (https://…)', 'Attach a file link (https://…)'),
                          prefixIcon: Icons.link,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _draft,
                              minLines: 1,
                              maxLines: 4,
                              style: const TextStyle(color: DesktopTokens.ink, fontSize: 13),
                              decoration: const InputDecoration(
                                filled: true,
                                fillColor: DesktopTokens.sunken,
                                hintText: 'اكتب رسالة…',
                                hintStyle: TextStyle(color: DesktopTokens.meta, fontSize: 12.5),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(10)),
                                  borderSide: BorderSide(color: DesktopTokens.hairline),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(10)),
                                  borderSide: BorderSide(color: DesktopTokens.hairline),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(10)),
                                  borderSide: BorderSide(color: DesktopTokens.accent),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: DesktopTokens.accent,
                              foregroundColor: DesktopTokens.onAccent,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              textStyle: commTextStyle(context, weight: FontWeight.w700, size: 12.5),
                            ),
                            onPressed: _busy ? null : _send,
                            icon: const Icon(Icons.send_outlined, size: 15),
                            label: Text(_t('ابعت', 'Send')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _messageBubble(CommMessage message) {
    final self = message.senderType == 'employee';
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        constraints: const BoxConstraints(maxWidth: 520),
        decoration: BoxDecoration(
          color: self ? DesktopTokens.raised : DesktopTokens.sunken,
          border: Border.all(color: DesktopTokens.hairline),
          borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_messageSender(message)} · ${commWhen(message.createdAt, arabic: _arabic)}',
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 10.5),
            ),
            const SizedBox(height: 3),
            SelectableText(
              message.body,
              style: const TextStyle(color: DesktopTokens.ink, fontSize: 13, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }

  String _messageSender(CommMessage message) {
    if (message.senderType == 'employee') {
      final known = _people.where((entry) => entry.userId == message.senderId).firstOrNull;
      if (known != null) return known.name;
      return _t('موظف ${commRef(message.senderId)}', 'Employee ${commRef(message.senderId)}');
    }
    return message.senderType;
  }

  Widget _meetingStrip(CommRoom room) {
    final session = _session;
    final isMeeting = room.roomType == 'group' || room.hasClient || _card == 'meeting' || _card == 'client-meeting';
    if (!isMeeting) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: DesktopTokens.hairline)),
      ),
      child: Row(
        children: [
          const Icon(Icons.videocam_outlined, size: 16, color: DesktopTokens.secondary),
          const SizedBox(width: 8),
          if (session == null) ...[
            Text(
              _t('مفيش اجتماع شغال', 'No active meeting'),
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
            ),
            const Spacer(),
            SizedBox(
              width: 150,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _providerCode.isEmpty ? null : _providerCode,
                  isExpanded: true,
                  dropdownColor: DesktopTokens.overlay,
                  style: commTextStyle(context, size: 12, weight: FontWeight.w400),
                  hint: Text(_t('المزوّد', 'Provider'), style: const TextStyle(color: DesktopTokens.meta, fontSize: 12)),
                  items: [
                    for (final provider in _providers)
                      DropdownMenuItem(value: provider.providerCode, child: Text(provider.providerName)),
                  ],
                  onChanged: (value) => setState(() => _providerCode = value ?? ''),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: DesktopTokens.ink,
                side: const BorderSide(color: DesktopTokens.hairline),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                textStyle: commTextStyle(context, size: 12, weight: FontWeight.w600),
              ),
              onPressed: _busy || _providerCode.isEmpty ? null : () => _startMeeting(room.roomId),
              child: Text(_t('ابدأ اجتماع', 'Start meeting')),
            ),
          ] else ...[
            Expanded(
              child: Text(
                _t(
                  'اجتماع شغال · ${session['provider_code']} · ${session['external_session_id']}',
                  'Meeting in progress · ${session['provider_code']} · ${session['external_session_id']}',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: DesktopTokens.ink, fontSize: 11.5),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: DesktopTokens.ink,
                side: const BorderSide(color: DesktopTokens.hairline),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                textStyle: commTextStyle(context, size: 12, weight: FontWeight.w600),
              ),
              onPressed: _busy ? null : _endMeeting,
              child: Text(_t('اقفل الاجتماع', 'End meeting')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _createPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('محادثة جديدة', 'New conversation'),
            style: const TextStyle(color: DesktopTokens.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 168,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: DesktopTokens.sunken,
                    border: Border.all(color: DesktopTokens.hairline),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _newType,
                      isExpanded: true,
                      dropdownColor: DesktopTokens.overlay,
                      style: commTextStyle(context, size: 12.5, weight: FontWeight.w400),
                      items: [
                        DropdownMenuItem(value: 'direct', child: Text(_t('مباشرة', 'Direct'))),
                        DropdownMenuItem(value: 'group', child: Text(_t('مجموعة', 'Group'))),
                      ],
                      onChanged: (value) => setState(() => _newType = value ?? 'direct'),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CommField(
                  controller: _newTitle,
                  hint: _t('اسم المحادثة (اختياري)', 'Conversation title (optional)'),
                  height: 48,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 220,
                child: CommField(
                  controller: _peopleSearch,
                  hint: _t('ضيف موظف بالاسم', 'Add an employee by name'),
                  prefixIcon: Icons.person_add_alt,
                  height: 48,
                  onChanged: _searchPeople,
                ),
              ),
            ],
          ),
          if (_directory.isNotEmpty || _participants.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final person in _participants)
                  InputChip(
                    label: Text(person.name, style: const TextStyle(fontSize: 11.5)),
                    backgroundColor: DesktopTokens.raised,
                    side: const BorderSide(color: DesktopTokens.hairline),
                    onDeleted: () => setState(() => _participants.remove(person)),
                  ),
                for (final entry in _directory)
                  if (!_participants.any((p) => p.userId == entry.userId))
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 14, color: DesktopTokens.secondary),
                      label: Text(entry.name, style: const TextStyle(fontSize: 11.5)),
                      backgroundColor: DesktopTokens.sunken,
                      side: const BorderSide(color: DesktopTokens.hairline),
                      onPressed: () => setState(() {
                        _participants.add(entry);
                        _directory = const [];
                        _peopleSearch.clear();
                      }),
                    ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: DesktopTokens.accent,
                  foregroundColor: DesktopTokens.onAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: commTextStyle(context, weight: FontWeight.w700, size: 12.5),
                ),
                onPressed: _participants.isEmpty || _creating ? null : _createRoom,
                icon: const Icon(Icons.add_comment_outlined, size: 15),
                label: Text(_creating ? _t('بيعمل…', 'Creating…') : _t('ابدأ المحادثة', 'Start conversation')),
              ),
              const SizedBox(width: 10),
              Text(
                _t('${_participants.length} مشارك', '${_participants.length} participant(s)'),
                style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  _t(
                    'المحادثات مع العملاء بتتعمل من الويب لحد ما اختيار العميل يتبنى هنا.',
                    'Conversations with clients are started on the web until client picking is built here.',
                  ),
                  style: const TextStyle(color: DesktopTokens.meta, fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _archivedPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('المحادثات المؤرشفة', 'Archived conversations'),
            style: const TextStyle(color: DesktopTokens.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            _t(
              'الأرشفة مش مسح: التاريخ والمرفقات وسجل التدقيق بيفضلوا موجودين. المسح النهائي للمالك أو المسؤول التقني بس، وبعد الأرشفة.',
              'Archive is not delete: history, attachments and the audit trail remain. Only the owner or a technical administrator may delete, and only once archived.',
            ),
            style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5, height: 1.55),
          ),
          const SizedBox(height: 10),
          if (_archived.isEmpty)
            Text(
              _t('مفيش محادثات مؤرشفة.', 'No archived conversations.'),
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 12),
            )
          else
            for (final room in _archived)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_roomLabel(room)} · ${_roomTypeLabel(room.roomType)}',
                        style: const TextStyle(color: DesktopTokens.ink, fontSize: 12.5),
                      ),
                    ),
                    Text(
                      commDay(room.archivedAt, arabic: _arabic),
                      style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DesktopTokens.ink,
                        side: const BorderSide(color: DesktopTokens.hairline),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                        textStyle: commTextStyle(context, size: 11.5, weight: FontWeight.w600),
                      ),
                      onPressed: _busy ? null : () => _archiveRoom(room.roomId, restore: true),
                      child: Text(_t('رجّع', 'Restore')),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
