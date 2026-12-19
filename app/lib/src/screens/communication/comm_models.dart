// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

/// The shapes the communication endpoints return, parsed once, tolerantly.
///
/// Field names are the backend's (snake_case, see
/// `app/api/routes/internal_mail.py` and `communications.py` on the server, and
/// the web's `MailModels.cs` / `CommunicationModels.cs`). Nothing here invents
/// a value: a missing field is null or zero, and a page says so rather than
/// drawing a plausible number.
library;

Map<String, dynamic>? _map(Object? value) =>
    value is Map<String, dynamic> ? value : (value is Map ? Map<String, dynamic>.from(value) : null);

List<Map<String, dynamic>> _maps(Object? value) => value is List
    ? [
        for (final row in value)
          if (_map(row) case final map?) map,
      ]
    : const [];

int _int(Object? value, [int fallback = 0]) => switch (value) {
  final int v => v,
  final num v => v.toInt(),
  final String v => int.tryParse(v) ?? fallback,
  _ => fallback,
};

int? _intOrNull(Object? value) => value == null ? null : _int(value);

String _str(Object? value, [String fallback = '']) => value is String ? value : (value == null ? fallback : '$value');

String? _strOrNull(Object? value) => value is String && value.isNotEmpty ? value : null;

bool _bool(Object? value, [bool fallback = false]) => switch (value) {
  final bool v => v,
  final num v => v != 0,
  final String v => v == 'true' || v == '1',
  _ => fallback,
};

DateTime? _date(Object? value) => value is String ? DateTime.tryParse(value) : null;

/// One person on a mail message. `email` is the internal address, which the
/// web shows in a left-to-right run inside the Arabic layout.
class MailPerson {
  const MailPerson({required this.userId, required this.name, this.email});

  final int userId;
  final String name;
  final String? email;

  static MailPerson? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return MailPerson(
      userId: _int(map['user_id']),
      name: _str(map['name'], '#${_int(map['user_id'])}'),
      email: _strOrNull(map['email']),
    );
  }

  static List<MailPerson> listFromJson(Object? value) => [
    for (final row in _maps(value))
      if (fromJson(row) case final person?) person,
  ];
}

/// A person in the address directory (`GET /internal/mail/directory`).
class MailDirectoryEntry {
  const MailDirectoryEntry({
    required this.userId,
    required this.name,
    this.email,
    this.jobTitle,
  });

  final int userId;
  final String name;
  final String? email;
  final String? jobTitle;

  MailPerson get asPerson => MailPerson(userId: userId, name: name, email: email);

  static List<MailDirectoryEntry> listFromJson(Object? value) => [
    for (final row in _maps(value))
      MailDirectoryEntry(
        userId: _int(row['user_id']),
        name: _str(row['name'], '#${_int(row['user_id'])}'),
        email: _strOrNull(row['email']),
        jobTitle: _strOrNull(row['job_title']),
      ),
  ];
}

class MailAttachment {
  const MailAttachment({
    required this.attachmentId,
    required this.filename,
    required this.contentType,
    required this.sizeBytes,
  });

  final int attachmentId;
  final String filename;
  final String contentType;
  final int sizeBytes;

  static List<MailAttachment> listFromJson(Object? value) => [
    for (final row in _maps(value))
      MailAttachment(
        attachmentId: _int(row['attachment_id']),
        filename: _str(row['filename'], 'file'),
        contentType: _str(row['content_type'], 'application/octet-stream'),
        sizeBytes: _int(row['size_bytes']),
      ),
  ];
}

/// One row of a mailbox listing.
class MailSummary {
  const MailSummary({
    required this.messageId,
    required this.threadId,
    required this.sender,
    required this.to,
    required this.subject,
    required this.snippet,
    required this.date,
    required this.isDraft,
    required this.isRead,
    required this.isStarred,
    required this.isTrashed,
    required this.inSent,
    required this.attachmentCount,
    required this.threadCount,
  });

  final int messageId;
  final int threadId;
  final MailPerson? sender;
  final List<MailPerson> to;
  final String subject;
  final String snippet;
  final DateTime? date;
  final bool isDraft;
  final bool isRead;
  final bool isStarred;
  final bool isTrashed;
  final bool inSent;
  final int attachmentCount;
  final int threadCount;

  static MailSummary? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return MailSummary(
      messageId: _int(map['message_id']),
      threadId: _int(map['thread_id']),
      sender: MailPerson.fromJson(map['sender']),
      to: MailPerson.listFromJson(map['to']),
      subject: _str(map['subject']),
      snippet: _str(map['snippet']),
      date: _date(map['date']),
      isDraft: _bool(map['is_draft']),
      isRead: _bool(map['is_read'], true),
      isStarred: _bool(map['is_starred']),
      isTrashed: _bool(map['is_trashed']),
      inSent: _bool(map['in_sent']),
      attachmentCount: _int(map['attachment_count']),
      threadCount: _int(map['thread_count'], 1),
    );
  }
}

class MailPageData {
  const MailPageData({
    required this.folder,
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final String folder;
  final List<MailSummary> items;
  final int page;
  final int pageSize;
  final int total;

  static MailPageData? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return MailPageData(
      folder: _str(map['folder']),
      items: [
        for (final row in _maps(map['items']))
          if (MailSummary.fromJson(row) case final item?) item,
      ],
      page: _int(map['page'], 1),
      pageSize: _int(map['page_size'], 50),
      total: _int(map['total']),
    );
  }
}

class MailDetail {
  const MailDetail({
    required this.messageId,
    required this.threadId,
    required this.sender,
    required this.to,
    required this.cc,
    required this.bcc,
    required this.subject,
    required this.body,
    required this.isDraft,
    required this.date,
    required this.isRead,
    required this.isStarred,
    required this.isTrashed,
    required this.attachments,
  });

  final int messageId;
  final int threadId;
  final MailPerson? sender;
  final List<MailPerson> to;
  final List<MailPerson> cc;
  final List<MailPerson> bcc;
  final String subject;
  final String body;
  final bool isDraft;
  final DateTime? date;
  final bool isRead;
  final bool isStarred;
  final bool isTrashed;
  final List<MailAttachment> attachments;

  static MailDetail? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return MailDetail(
      messageId: _int(map['message_id']),
      threadId: _int(map['thread_id']),
      sender: MailPerson.fromJson(map['sender']),
      to: MailPerson.listFromJson(map['to']),
      cc: MailPerson.listFromJson(map['cc']),
      bcc: MailPerson.listFromJson(map['bcc']),
      subject: _str(map['subject']),
      body: _str(map['body']),
      isDraft: _bool(map['is_draft']),
      date: _date(map['date']),
      isRead: _bool(map['is_read'], true),
      isStarred: _bool(map['is_starred']),
      isTrashed: _bool(map['is_trashed']),
      attachments: MailAttachment.listFromJson(map['attachments']),
    );
  }
}

class MailThreadData {
  const MailThreadData({
    required this.focusMessageId,
    required this.subject,
    required this.messages,
  });

  final int focusMessageId;
  final String subject;
  final List<MailDetail> messages;

  static MailThreadData? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return MailThreadData(
      focusMessageId: _int(map['focus_message_id']),
      subject: _str(map['subject']),
      messages: [
        for (final row in _maps(map['messages']))
          if (MailDetail.fromJson(row) case final detail?) detail,
      ],
    );
  }
}

/// The five folder badges, the person's own address and the Trash retention
/// the server applies.
class MailFolderCounts {
  const MailFolderCounts({
    required this.myAddress,
    required this.inboxUnread,
    required this.inboxTotal,
    required this.starred,
    required this.drafts,
    required this.trash,
    required this.trashRetentionDays,
  });

  final String? myAddress;
  final int inboxUnread;
  final int inboxTotal;
  final int starred;
  final int drafts;
  final int trash;
  final int trashRetentionDays;

  static MailFolderCounts? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return MailFolderCounts(
      myAddress: _strOrNull(map['my_address']),
      inboxUnread: _int(map['inbox_unread']),
      inboxTotal: _int(map['inbox_total']),
      starred: _int(map['starred']),
      drafts: _int(map['drafts']),
      trash: _int(map['trash']),
      trashRetentionDays: _int(map['trash_retention_days'], 30),
    );
  }
}

/// Who is in a room, and in what capacity.
class CommParticipant {
  const CommParticipant({
    required this.participantId,
    required this.participantType,
    required this.appUserId,
    required this.clientContactId,
    required this.clientPortalUserId,
    required this.participantRole,
    required this.joinedAt,
    required this.leftAt,
  });

  final int participantId;
  final String participantType;
  final int? appUserId;
  final int? clientContactId;
  final int? clientPortalUserId;
  final String participantRole;
  final DateTime? joinedAt;
  final DateTime? leftAt;

  bool get present => leftAt == null;
  bool get isEmployee => participantType == 'employee';

  static CommParticipant? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return CommParticipant(
      participantId: _int(map['participant_id']),
      participantType: _str(map['participant_type'], 'employee'),
      appUserId: _intOrNull(map['app_user_id']),
      clientContactId: _intOrNull(map['client_contact_id']),
      clientPortalUserId: _intOrNull(map['client_portal_user_id']),
      participantRole: _str(map['participant_role'], 'member'),
      joinedAt: _date(map['joined_at']),
      leftAt: _date(map['left_at']),
    );
  }

  static List<CommParticipant> listFromJson(Object? value) => [
    for (final row in _maps(value))
      if (fromJson(row) case final participant?) participant,
  ];
}

class CommContext {
  const CommContext({
    required this.contextId,
    required this.contextType,
    required this.contextEntityId,
  });

  final int contextId;
  final String contextType;
  final int contextEntityId;

  static List<CommContext> listFromJson(Object? value) => [
    for (final row in _maps(value))
      CommContext(
        contextId: _int(row['context_id']),
        contextType: _str(row['context_type']),
        contextEntityId: _int(row['context_entity_id']),
      ),
  ];
}

/// One conversation: a direct chat, a group, or a client room.
class CommRoom {
  const CommRoom({
    required this.roomId,
    required this.roomType,
    required this.title,
    required this.createdByUserId,
    required this.createdAt,
    required this.archivedAt,
    required this.participants,
    required this.contexts,
  });

  final int roomId;
  final String roomType;
  final String? title;
  final int createdByUserId;
  final DateTime? createdAt;
  final DateTime? archivedAt;
  final List<CommParticipant> participants;
  final List<CommContext> contexts;

  bool get archived => archivedAt != null;
  bool get isDirect => roomType == 'direct';
  List<CommParticipant> get present => [
    for (final participant in participants)
      if (participant.present) participant,
  ];
  bool get employeeOnly => participants.every((p) => p.isEmployee);
  bool get hasClient => participants.any((p) => !p.isEmployee);

  static CommRoom? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return CommRoom(
      roomId: _int(map['room_id']),
      roomType: _str(map['room_type'], 'direct'),
      title: _strOrNull(map['title']),
      createdByUserId: _int(map['created_by_user_id']),
      createdAt: _date(map['created_at']),
      archivedAt: _date(map['archived_at']),
      participants: CommParticipant.listFromJson(map['participants']),
      contexts: CommContext.listFromJson(map['contexts']),
    );
  }

  static List<CommRoom> listFromJson(Object? value) => [
    for (final row in _maps(value))
      if (fromJson(row) case final room?) room,
  ];
}

class CommMessage {
  const CommMessage({
    required this.messageId,
    required this.roomId,
    required this.senderType,
    required this.senderId,
    required this.messageType,
    required this.body,
    required this.createdAt,
    required this.deletedAt,
  });

  final int messageId;
  final int roomId;
  final String senderType;
  final int senderId;
  final String messageType;
  final String body;
  final DateTime? createdAt;
  final DateTime? deletedAt;

  static CommMessage? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return CommMessage(
      messageId: _int(map['message_id']),
      roomId: _int(map['room_id']),
      senderType: _str(map['sender_type'], 'employee'),
      senderId: _int(map['sender_id']),
      messageType: _str(map['message_type'], 'text'),
      body: _str(map['body']),
      createdAt: _date(map['created_at']),
      deletedAt: _date(map['deleted_at']),
    );
  }

  static List<CommMessage> listFromJson(Object? value) => [
    for (final row in _maps(value))
      if (fromJson(row) case final message?) message,
  ];
}

/// The communication stream, kept apart from the task/escalation stream.
class CommNotification {
  const CommNotification({
    required this.notificationId,
    required this.notificationType,
    required this.message,
    required this.roomId,
    required this.sessionId,
    required this.createdAt,
    required this.readAt,
  });

  final int notificationId;
  final String notificationType;
  final String? message;
  final int? roomId;
  final int? sessionId;
  final DateTime? createdAt;
  final DateTime? readAt;

  bool get unread => readAt == null;

  static CommNotification? fromJson(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    return CommNotification(
      notificationId: _int(map['notification_id']),
      notificationType: _str(map['notification_type'], 'communication'),
      message: _strOrNull(map['message']),
      roomId: _intOrNull(map['room_id']),
      sessionId: _intOrNull(map['session_id']),
      createdAt: _date(map['created_at']),
      readAt: _date(map['read_at']),
    );
  }

  static List<CommNotification> listFromJson(Object? value) => [
    for (final row in _maps(value))
      if (fromJson(row) case final notification?) notification,
  ];
}

class CommProvider {
  const CommProvider({
    required this.providerCode,
    required this.providerName,
    required this.isNative,
    required this.isEnabled,
  });

  final String providerCode;
  final String providerName;
  final bool isNative;
  final bool isEnabled;

  static List<CommProvider> listFromJson(Object? value) => [
    for (final row in _maps(value))
      CommProvider(
        providerCode: _str(row['provider_code']),
        providerName: _str(row['provider_name'], _str(row['provider_code'])),
        isNative: _bool(row['is_native']),
        isEnabled: _bool(row['is_enabled']),
      ),
  ];
}

/// One scope's current communication policy version.
class CommPolicySummary {
  const CommPolicySummary({
    required this.policyId,
    required this.scopeType,
    required this.target,
    required this.currentVersion,
    required this.updatedAt,
  });

  final int policyId;
  final String scopeType;
  final String target;
  final int currentVersion;
  final DateTime? updatedAt;

  static String _target(Map<String, dynamic> scope) {
    if (_intOrNull(scope['department_id']) case final id?) return 'department $id';
    if (_intOrNull(scope['organizational_role_id']) case final id?) return 'role $id';
    if (_intOrNull(scope['client_id']) case final id?) return 'client $id';
    if (_intOrNull(scope['project_id']) case final id?) return 'project $id';
    if (_intOrNull(scope['room_id']) case final id?) return 'room $id';
    return '—';
  }

  static List<CommPolicySummary> listFromJson(Object? value) => [
    for (final row in _maps(value))
      CommPolicySummary(
        policyId: _int(row['policy_id']),
        scopeType: _str(_map(row['scope'])?['scope_type']),
        target: _target(_map(row['scope']) ?? const {}),
        currentVersion: _int(row['current_version']),
        updatedAt: _date(row['updated_at']),
      ),
  ];
}

/// `1.4 MB` — the same sizes the web shows next to an attachment.
String mailFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
