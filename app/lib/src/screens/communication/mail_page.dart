// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'comm_kit.dart';
import 'comm_models.dart';

/// Internal Mail on the desktop: the same mailbox the web draws at
/// `/communications/mail` -- Inbox, Starred, Sent, Drafts and Trash, a reading
/// pane with the whole thread, replies and forwards, search, bulk actions, the
/// Trash retention the server applies, and a compose window that sends through
/// the same draft endpoint the web uses.
///
/// What it deliberately does not do: edit a saved draft in place. Sending an
/// edited draft still works -- it is sent as a new draft and the old copy is
/// moved to Trash -- and an attachment that arrived on a message is listed with
/// its name and size and says where it can be opened.
class InternalMailPage extends StatefulWidget {
  const InternalMailPage({
    super.key,
    required this.api,
    this.onUnauthorized,
    this.onUnreadChanged,
  });

  final PageApi api;
  final VoidCallback? onUnauthorized;

  /// Called with the Inbox unread count every time the page reads it, so the
  /// badge in the top bar follows the mailbox instead of its own timer. The
  /// page is the only thing that knows a message was just read, trashed or sent.
  final ValueChanged<int>? onUnreadChanged;

  @override
  State<InternalMailPage> createState() => _InternalMailPageState();
}

class _InternalMailPageState extends State<InternalMailPage> {
  static const _folders = <String>['inbox', 'starred', 'sent', 'drafts', 'trash'];
  static const _pageSize = 50;

  final _search = TextEditingController();
  final _selected = <int>{};
  final _expanded = <int>{};

  String _folder = 'inbox';
  int _page = 1;
  bool _unreadOnly = false;
  String _appliedSearch = '';

  MailFolderCounts? _counts;
  MailPageData? _pageData;
  MailThreadData? _thread;
  int? _openMessageId;

  bool _loading = true;
  bool _busy = false;
  String? _note;
  String? _toast;

  _Compose? _compose;
  String _signature = '';
  List<MailDirectoryEntry> _directory = const [];
  String _directoryFor = '';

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
    _search.dispose();
    _compose?.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- reading

  Future<void> _load({bool keepOpenMessage = true}) async {
    final revision = ++_revision;
    setState(() => _loading = true);
    final counts = await widget.api.get('/internal/mail/folders');
    final list = await widget.api.get(
      '/internal/mail/messages',
      query: {
        'folder': _folder,
        'page': '$_page',
        'page_size': '$_pageSize',
        'unread_only': _unreadOnly ? 'true' : 'false',
        if (_appliedSearch.isNotEmpty) 'search': _appliedSearch,
      },
    );
    if (!mounted || revision != _revision) return;
    if (counts.kind == ApiResultKind.unauthorized || list.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
    setState(() {
      _loading = false;
      _counts = counts.kind == ApiResultKind.ok ? MailFolderCounts.fromJson(counts.json) : _counts;
      if (list.kind == ApiResultKind.ok) {
        _pageData = MailPageData.fromJson(list.json);
        _note = null;
      } else {
        _pageData = null;
        _note = _readFailure(list);
      }
      _selected.removeWhere((id) => !(_pageData?.items.any((m) => m.messageId == id) ?? false));
    });
    final fresh = _counts;
    if (counts.kind == ApiResultKind.ok && fresh != null) {
      widget.onUnreadChanged?.call(fresh.inboxUnread);
    }
    final open = _openMessageId;
    if (keepOpenMessage && open != null) await _openMessage(open, silent: true);
  }

  String? _readFailure(ApiResult result) => switch (result.kind) {
    ApiResultKind.locked => _t('البرنامج مقفول. افتحه بالرقم السري الأول.', 'The app is locked. Open it with the PIN first.'),
    ApiResultKind.offline => _t('مفيش اتصال بالسيرفر. البريد بيقرا من السيرفر.', 'No connection. Mail is read from the server.'),
    ApiResultKind.unauthorized => _t('الجلسة انتهت. سجّل الدخول تاني.', 'The session ended. Sign in again.'),
    _ => _t('مقدرناش نقرا البريد دلوقتي.', 'Mail could not be read just now.'),
  };

  Future<void> _openFolder(String folder) async {
    if (_folder == folder) return;
    setState(() {
      _folder = folder;
      _page = 1;
      _appliedSearch = '';
      _search.clear();
      _selected.clear();
      _openMessageId = null;
      _thread = null;
    });
    await _load();
  }

  Future<void> _openMessage(int messageId, {bool silent = false}) async {
    if (!silent) setState(() => _openMessageId = messageId);
    final result = await widget.api.get('/internal/mail/messages/$messageId');
    if (!mounted) return;
    if (result.kind != ApiResultKind.ok) {
      if (!silent) setState(() => _note = _readFailure(result));
      return;
    }
    final thread = MailThreadData.fromJson(result.json);
    setState(() {
      _thread = thread;
      _expanded.add(messageId);
      if (thread != null) {
        for (final message in thread.messages) {
          if (!message.isRead) _markLocalRead(message.messageId);
        }
      }
    });
    // Opening an unread message marks it read, exactly as the web does.
    final unread = thread?.messages.where((m) => !m.isRead).map((m) => m.messageId).toList() ?? const <int>[];
    if (unread.isNotEmpty) {
      unawaitedAction(() => _action(unread, 'read', refresh: true));
    }
  }

  void _markLocalRead(int messageId) {
    final data = _pageData;
    if (data == null) return;
    final items = [
      for (final item in data.items)
        item.messageId == messageId
            ? MailSummary(
                messageId: item.messageId,
                threadId: item.threadId,
                sender: item.sender,
                to: item.to,
                subject: item.subject,
                snippet: item.snippet,
                date: item.date,
                isDraft: item.isDraft,
                isRead: true,
                isStarred: item.isStarred,
                isTrashed: item.isTrashed,
                inSent: item.inSent,
                attachmentCount: item.attachmentCount,
                threadCount: item.threadCount,
              )
            : item,
    ];
    _pageData = MailPageData(
      folder: data.folder,
      items: items,
      page: data.page,
      pageSize: data.pageSize,
      total: data.total,
    );
  }

  // ---------------------------------------------------------------- writing

  Future<void> _action(List<int> ids, String action, {bool refresh = true}) async {
    if (ids.isEmpty) return;
    final result = await widget.api.post(
      '/internal/mail/messages/actions',
      body: {'message_ids': ids, 'action': action},
    );
    if (!mounted) return;
    if (result.kind != ApiResultKind.ok) {
      setState(() => _note = _writeFailure(result));
      return;
    }
    if (refresh) await _load();
  }

  String _writeFailure(ApiResult result) => switch (result.kind) {
    ApiResultKind.locked => _t('البرنامج مقفول.', 'The app is locked.'),
    ApiResultKind.offline => _t('مفيش اتصال. الحركة محتاجة السيرفر.', 'No connection. This action needs the server.'),
    ApiResultKind.unauthorized => _t('الجلسة انتهت. سجّل الدخول تاني.', 'The session ended. Sign in again.'),
    ApiResultKind.failed => _t('السيرفر رفض الحركة (${result.status ?? '؟'}).', 'The server refused (${result.status ?? '?'}).'),
    _ => _t('الحركة ما تمتش.', 'That did not go through.'),
  };

  Future<void> _trash(List<int> ids) async {
    if (ids.isEmpty) return;
    setState(() => _busy = true);
    final result = await widget.api.post(
      '/internal/mail/messages/actions',
      body: {'message_ids': ids, 'action': 'trash'},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _writeFailure(result);
      _selected.clear();
    });
    if (result.kind == ApiResultKind.ok) {
      await _load();
      if (!mounted) return;
      setState(() => _toast = _t('تم نقلها إلى سلة المحذوفات', 'Moved to Trash'));
      _undo = () => _action(ids, 'restore');
    }
  }

  Future<void> _deleteForever(List<int> ids) async {
    if (ids.isEmpty) return;
    setState(() => _busy = true);
    final result = await widget.api.post(
      '/internal/mail/messages/delete-forever',
      body: {'message_ids': ids},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _writeFailure(result);
      _selected.clear();
      if (_thread?.messages.any((m) => ids.contains(m.messageId)) ?? false) {
        _thread = null;
        _openMessageId = null;
      }
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _emptyTrash() async {
    setState(() => _busy = true);
    final result = await widget.api.post('/internal/mail/trash/empty');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _writeFailure(result);
      _thread = null;
      _openMessageId = null;
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _toggleStar(MailSummary row) async {
    await _action([row.messageId], row.isStarred ? 'unstar' : 'star');
  }

  Future<void> _searchDirectory(String query, String field) async {
    setState(() => _directoryFor = field);
    final result = await widget.api.get(
      '/internal/mail/directory',
      query: {'limit': '8', if (query.trim().isNotEmpty) 'search': query.trim()},
    );
    if (!mounted || _compose == null) return;
    setState(() {
      _directory = result.kind == ApiResultKind.ok
          ? MailDirectoryEntry.listFromJson(result.json)
          : const [];
    });
  }

  void _applySearch() {
    setState(() {
      _appliedSearch = _search.text.trim();
      _page = 1;
      _selected.clear();
    });
    _load();
  }

  // ---------------------------------------------------------------- compose

  void _startCompose({String mode = 'new', MailDetail? source}) {
    _compose?.dispose();
    final compose = _Compose(mode: mode);
    if (source != null && mode == 'reply') {
      final sender = source.sender;
      if (sender != null) compose.to.add(sender);
      compose.subjectField.text = source.subject.toLowerCase().startsWith('re:')
          ? source.subject
          : 'Re: ${source.subject}';
      compose.bodyField.text = '\n\n---\n${source.body}';
      compose.inReplyTo = source.messageId;
    } else if (source != null && mode == 'replyAll') {
      final sender = source.sender;
      if (sender != null) compose.to.add(sender);
      for (final person in source.to) {
        if (person.userId != sender?.userId) compose.to.add(person);
      }
      for (final person in source.cc) {
        if (person.userId != sender?.userId) compose.cc.add(person);
      }
      compose.showCc = compose.cc.isNotEmpty;
      compose.subjectField.text = source.subject.toLowerCase().startsWith('re:')
          ? source.subject
          : 'Re: ${source.subject}';
      compose.bodyField.text = '\n\n---\n${source.body}';
      compose.inReplyTo = source.messageId;
    } else if (source != null && mode == 'forward') {
      compose.subjectField.text = source.subject.toLowerCase().startsWith('fwd:')
          ? source.subject
          : 'Fwd: ${source.subject}';
      compose.bodyField.text = '\n\n---\n${source.body}';
      compose.forwardOf = source.messageId;
    } else if (source != null && mode == 'draft') {
      compose.existingDraftId = source.messageId;
      compose.to.addAll(source.to);
      compose.cc.addAll(source.cc);
      compose.showCc = source.cc.isNotEmpty;
      compose.subjectField.text = source.subject;
      compose.bodyField.text = source.body;
    }
    setState(() {
      _compose = compose;
      _directory = const [];
      _directoryFor = '';
    });
  }

  Future<bool> _persistDraft(_Compose compose) async {
    final result = await widget.api.post(
      '/internal/mail/drafts',
      body: {
        'subject': compose.subjectField.text,
        'body': compose.bodyWithSignature(_signature),
        'to': [for (final person in compose.to) person.userId],
        'cc': [for (final person in compose.cc) person.userId],
        'bcc': [for (final person in compose.bcc) person.userId],
        'in_reply_to_message_id': compose.inReplyTo,
        'forwarded_message_id': compose.forwardOf,
      },
    );
    if (!mounted) return false;
    if (result.kind != ApiResultKind.ok) {
      setState(() {
        compose.error = _writeFailure(result);
        compose.status = null;
      });
      return false;
    }
    final detail = MailDetail.fromJson(result.json);
    compose.draftId = detail?.messageId;
    setState(() => compose.status = _t('تم حفظ المسودة', 'Draft saved'));
    return true;
  }

  Future<void> _saveDraft() async {
    final compose = _compose;
    if (compose == null || compose.sending) return;
    setState(() => compose.saving = true);
    await _persistDraft(compose);
    if (!mounted) return;
    setState(() => compose.saving = false);
    await _load();
  }

  Future<void> _send() async {
    final compose = _compose;
    if (compose == null || compose.sending) return;
    if (compose.to.isEmpty) {
      setState(() => compose.error = _t('أضف مستلمًا واحدًا على الأقل.', 'Add at least one recipient.'));
      return;
    }
    setState(() {
      compose.sending = true;
      compose.error = null;
    });
    final created = await _persistDraft(compose);
    if (!created || !mounted) {
      setState(() => compose.sending = false);
      return;
    }
    final draftId = compose.draftId;
    if (draftId == null) {
      setState(() {
        compose.sending = false;
        compose.error = _t('المسودة لم تُحفظ، فلم يُرسل شيء.', 'The draft was not saved, so nothing was sent.');
      });
      return;
    }
    final result = await widget.api.post('/internal/mail/drafts/$draftId/send');
    if (!mounted) return;
    if (result.kind != ApiResultKind.ok) {
      setState(() {
        compose.sending = false;
        compose.error = _writeFailure(result);
      });
      return;
    }
    // An edited draft was sent as a new one; the old copy goes to Trash so the
    // mailbox does not hold two versions of the same letter.
    final old = compose.existingDraftId;
    if (old != null && old != draftId) {
      unawaitedAction(() => _action([old], 'trash', refresh: false));
    }
    setState(() {
      _compose = null;
      _toast = _t('تم إرسال الرسالة', 'Sent');
    });
    _undo = null;
    await _load();
  }

  /// The web's Attach files: pick files with the system dialog, then upload
  /// each one to the saved draft, the same route and the same body the web
  /// sends -- POST /internal/mail/drafts/{id}/attachments with the bytes as
  /// data_base64. A draft has to exist first, so one is saved if the window
  /// has not saved it yet.
  Future<void> _attachFiles(_Compose compose) async {
    if (compose.sending) return;
    final picked = await openFiles();
    if (picked.isEmpty || !mounted) return;
    if (compose.draftId == null) {
      final saved = await _persistDraft(compose);
      if (!saved || !mounted) return;
    }
    final draftId = compose.draftId;
    if (draftId == null) return;
    for (final file in picked) {
      setState(() => compose.uploading.add(file.name));
      final bytes = await file.readAsBytes();
      final result = await widget.api.post(
        '/internal/mail/drafts/$draftId/attachments',
        body: {
          'filename': file.name,
          'content_type': (file.mimeType ?? '').isEmpty ? 'application/octet-stream' : file.mimeType,
          'data_base64': base64Encode(bytes),
        },
      );
      if (!mounted) return;
      setState(() {
        compose.uploading.remove(file.name);
        if (result.kind == ApiResultKind.ok) {
          final row = result.json is Map ? result.json as Map : const {};
          compose.attachments.add((
            attachmentId: row['attachment_id'] is int ? row['attachment_id'] as int : 0,
            filename: '${row['filename'] ?? file.name}',
            sizeBytes: row['size_bytes'] is int ? row['size_bytes'] as int : bytes.length,
          ));
        } else {
          compose.error = _writeFailure(result);
        }
      });
    }
  }

  /// Removing a chip has to remove the file from the draft too, or the
  /// message would still carry what the person took off: the web calls
  /// DELETE /internal/mail/drafts/{id}/attachments/{attachmentId}.
  Future<void> _removeAttachment(_Compose compose, int attachmentId, String filename) async {
    final draftId = compose.draftId;
    if (draftId == null || attachmentId == 0) {
      setState(() => compose.attachments.removeWhere((file) => file.filename == filename));
      return;
    }
    final result = await widget.api.delete('/internal/mail/drafts/$draftId/attachments/$attachmentId');
    if (!mounted) return;
    if (result.kind != ApiResultKind.ok && result.kind != ApiResultKind.notFound) {
      setState(() => compose.error = _writeFailure(result));
      return;
    }
    setState(() => compose.attachments.removeWhere((file) => file.attachmentId == attachmentId));
  }

  /// The web's Discard draft: delete the saved draft on the server (the route
  /// is DELETE /internal/mail/drafts/{id}) and close the window. A window with
  /// nothing saved yet has nothing to discard, so it just closes.
  Future<void> _discardDraft(_Compose compose) async {
    final draftId = compose.draftId ?? compose.existingDraftId;
    if (draftId == null) {
      setState(() => _compose = null);
      return;
    }
    setState(() => compose.saving = true);
    final result = await widget.api.delete('/internal/mail/drafts/$draftId');
    if (!mounted) return;
    if (result.kind != ApiResultKind.ok && result.kind != ApiResultKind.notFound) {
      setState(() {
        compose.saving = false;
        compose.error = _readFailure(result);
      });
      return;
    }
    setState(() {
      _compose = null;
      _toast = _t('تم تجاهل المسودة.', 'Draft discarded.');
    });
    _undo = null;
    await _load();
  }

  void unawaitedAction(Future<void> Function() work) {
    work();
  }

  VoidCallback? _undo;

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final counts = _counts;
    return Stack(
      children: [
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(38, 30, 38, 14),
                child: CommHeading(
                  eyebrow: _t('التواصل', 'Communication'),
                  title: _t('البريد الداخلي', 'Internal Mail'),
                  subtitle: counts?.myAddress == null
                      ? _t('بريد بين الموظفين، بمسودات ومرفقات وسلة مهملات.', 'Mail between employees, with drafts, attachments and a Trash.')
                      : _t('عنوانك: ${counts?.myAddress}', 'Your address: ${counts?.myAddress}'),
                  // The web's header is the title and the address line, and
                  // nothing else: the unread count is the Inbox badge on the
                  // rail, and Refresh is the first button of the list toolbar.
                  // No count is drawn here at all, so there is none to withhold
                  // when the line is down.
                  trailing: const [],
                ),
              ),
              const Divider(height: 1, color: DesktopTokens.hairline),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 16, 28, 22),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 216, child: _folderRail(counts)),
                      const SizedBox(width: 14),
                      Expanded(flex: 5, child: _listPane()),
                      const SizedBox(width: 14),
                      Expanded(flex: 6, child: _readerPane()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_compose != null)
          if (_compose!.maximized)
            Positioned.fill(
              child: ColoredBox(
                color: DesktopTokens.canvas.withValues(alpha: 0.82),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: _composeWindow(_compose!),
                  ),
                ),
              ),
            )
          else
            PositionedDirectional(
              end: 28,
              bottom: 22,
              child: _composeWindow(_compose!),
            ),
        if (_toast != null)
          PositionedDirectional(
            start: 38,
            bottom: 24,
            child: _toastBar(),
          ),
      ],
    );
  }

  Widget _folderRail(MailFolderCounts? counts) {
    // The web's FolderBadge counts three folders and no more: the Inbox's
    // unread, the drafts and the trash. Starred and Sent carry no number, so
    // neither does this rail.
    int badge(String folder) => switch (folder) {
      'inbox' => counts?.inboxUnread ?? 0,
      'drafts' => counts?.drafts ?? 0,
      'trash' => counts?.trash ?? 0,
      _ => 0,
    };
    final icons = {
      'inbox': Icons.inbox_outlined,
      'starred': Icons.star_outline,
      'sent': Icons.send_outlined,
      'drafts': Icons.drafts_outlined,
      'trash': Icons.delete_outline,
    };
    // The web's own folder names, word for word.
    final labels = {
      'inbox': _t('البريد الوارد', 'Inbox'),
      'starred': _t('المعلّمة بنجمة', 'Starred'),
      // اتبعت is the deployed web's own word for this key: its bundle pairs
      // "Sent" with اتبعت twice. The audit's table says البريد الصادر, but that
      // string appears once in the deployed bundle and never beside Sent.
      'sent': _t('اتبعت', 'Sent'),
      'drafts': _t('المسودات', 'Drafts'),
      'trash': _t('سلة المحذوفات', 'Trash'),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DesktopTokens.raised,
        border: Border.all(color: DesktopTokens.cardRim),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: DesktopTokens.accent,
                foregroundColor: DesktopTokens.onAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: commTextStyle(context, weight: FontWeight.w700, size: 13.5),
              ),
              onPressed: () => _startCompose(),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: Text(_t('إنشاء', 'Compose')),
            ),
            const SizedBox(height: 12),
            for (final folder in _folders)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Material(
                  color: _folder == folder ? DesktopTokens.raised : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _openFolder(folder),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            icons[folder],
                            size: 17,
                            color: _folder == folder ? DesktopTokens.accent : DesktopTokens.meta,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              labels[folder]!,
                              style: TextStyle(
                                color: _folder == folder ? DesktopTokens.ink : DesktopTokens.secondary,
                                fontSize: 13.5,
                                fontWeight: _folder == folder ? FontWeight.w700 : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (badge(folder) > 0)
                            CommChip(
                              '${badge(folder)}',
                              tone: folder == 'inbox' ? CommTone.accent : CommTone.neutral,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            Text(
              _folder == 'trash'
                  ? _t(
                      'تُحذف الرسائل الموجودة في سلة المحذوفات نهائيًا بعد ${counts?.trashRetentionDays ?? 30} يومًا. الحذف يزيل نسختك أنت فقط ويحتفظ الآخرون بنسخهم.',
                      'Messages in Trash are deleted forever after ${counts?.trashRetentionDays ?? 30} days. Deleting only removes your own copy; other people keep theirs.',
                    )
                  : _t('البريد الداخلي بين الموظفين فقط.', 'Internal mail stays between employees.'),
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5, height: 1.55),
            ),
          ],
        ),
      ),
    );
  }

  Widget _listPane() {
    final data = _pageData;
    final items = data?.items ?? const <MailSummary>[];
    final allSelected = items.isNotEmpty && items.every((m) => _selected.contains(m.messageId));
    final toolbar = <Widget>[
      CommIconButton(
        icon: allSelected ? Icons.check_box : Icons.check_box_outline_blank,
        tooltip: _t('تحديد الكل', 'Select all'),
        selected: allSelected,
        onPressed: items.isEmpty
            ? null
            : () => setState(() {
                if (allSelected) {
                  _selected.clear();
                } else {
                  _selected.addAll(items.map((m) => m.messageId));
                }
              }),
      ),
      const SizedBox(width: 4),
      CommIconButton(
        icon: Icons.refresh,
        tooltip: _t('تحديث', 'Refresh'),
        onPressed: _loading ? null : () => _load(),
      ),
      const SizedBox(width: 4),
      if (_selected.isNotEmpty) ...[
        if (_folder == 'trash') ...[
          CommIconButton(
            icon: Icons.restore_from_trash_outlined,
            tooltip: _t('استعادة', 'Restore'),
            onPressed: _busy ? null : () => _action(_selected.toList(), 'restore'),
          ),
          CommIconButton(
            icon: Icons.delete_forever_outlined,
            tooltip: _t('حذف نهائي', 'Delete forever'),
            danger: true,
            onPressed: _busy ? null : () => _deleteForever(_selected.toList()),
          ),
        ] else if (_folder == 'drafts') ...[
          CommIconButton(
            icon: Icons.delete_outline,
            tooltip: _t('تجاهل المسودات', 'Discard drafts'),
            danger: true,
            onPressed: _busy ? null : () => _action(_selected.toList(), 'trash'),
          ),
        ] else ...[
          CommIconButton(
            icon: Icons.delete_outline,
            tooltip: _t('نقل إلى سلة المحذوفات', 'Move to Trash'),
            danger: true,
            onPressed: _busy ? null : () => _trash(_selected.toList()),
          ),
          CommIconButton(
            icon: Icons.drafts_outlined,
            tooltip: _t('تمييز كمقروءة', 'Mark as read'),
            onPressed: _busy ? null : () => _action(_selected.toList(), 'read'),
          ),
          CommIconButton(
            icon: Icons.mark_email_unread_outlined,
            tooltip: _t('تمييز كغير مقروءة', 'Mark as unread'),
            onPressed: _busy ? null : () => _action(_selected.toList(), 'unread'),
          ),
          CommIconButton(
            icon: Icons.star_outline,
            tooltip: _t('تمييز بنجمة', 'Star'),
            onPressed: _busy ? null : () => _action(_selected.toList(), 'star'),
          ),
        ],
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Text(
            _t('تم تحديد ${_selected.length}', '${_selected.length} selected'),
            style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
          ),
        ),
      ] else if (_folder == 'trash' && items.isNotEmpty)
        CommIconButton(
          icon: Icons.delete_sweep_outlined,
          tooltip: _t('إفراغ سلة المحذوفات الآن', 'Empty Trash now'),
          danger: true,
          onPressed: _busy ? null : _emptyTrash,
        ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: DesktopTokens.raised,
        border: Border.all(color: DesktopTokens.cardRim),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: Row(
              children: [
                ...toolbar,
                const Spacer(),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
                    child: CommField(
                      controller: _search,
                      hint: _t('البحث في البريد', 'Search mail'),
                      prefixIcon: Icons.search,
                      onSubmitted: (_) => _applySearch(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CommIconButton(
                  icon: _unreadOnly ? Icons.mark_email_unread : Icons.mark_email_read_outlined,
                  tooltip: _t('غير المقروء بس', 'Unread only'),
                  selected: _unreadOnly,
                  onPressed: () {
                    setState(() {
                      _unreadOnly = !_unreadOnly;
                      _page = 1;
                    });
                    _load();
                  },
                ),
              ],
            ),
          ),
          if (_folder == 'trash')
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Text(
                _t(
                  'تُحذف الرسائل الموجودة في سلة المحذوفات نهائيًا بعد ${_counts?.trashRetentionDays ?? 30} يومًا. الحذف يزيل نسختك أنت فقط ويحتفظ الآخرون بنسخهم.',
                  'Messages in Trash are deleted forever after ${_counts?.trashRetentionDays ?? 30} days. Deleting only removes your own copy; other people keep theirs.',
                ),
                style: const TextStyle(color: DesktopTokens.secondary, fontSize: 11.5, height: 1.5),
              ),
            ),
          if (_appliedSearch.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Text(
                    _t('نتائج البحث عن "${_appliedSearch}"', 'Results for "$_appliedSearch"'),
                    style: const TextStyle(color: DesktopTokens.secondary, fontSize: 11.5),
                  ),
                  TextButton(
                    onPressed: () {
                      _search.clear();
                      _applySearch();
                    },
                    child: Text(_t('مسح البحث', 'Clear search'), style: const TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          if (_note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Text(
                _note!,
                style: const TextStyle(color: DesktopTokens.warning, fontSize: 11.5),
              ),
            ),
          const Divider(height: 1, color: DesktopTokens.hairline),
          Expanded(
            child: _loading && data == null
                ? const Center(child: CircularProgressIndicator(color: DesktopTokens.accent))
                : items.isEmpty
                ? CommEmpty(
                    eyebrow: _t('مفيش رسائل', 'Nothing here'),
                    title: _emptyText,
                    description: _t('المسودات والمرسل والمهملات ليها صناديق لوحدها.', 'Drafts, Sent and Trash each have their own box.'),
                    icon: Icons.mail_outline,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: items.length,
                    itemBuilder: (context, index) => _mailRow(items[index]),
                  ),
          ),
          if (data != null && data.total > 0) _pager(data),
        ],
      ),
    );
  }

  String get _emptyText {
    if (_appliedSearch.isNotEmpty) return _t('لا توجد رسائل تطابق بحثك.', 'No mail matches the search.');
    return switch (_folder) {
      'inbox' => _unreadOnly
          ? _t('لا توجد رسائل غير مقروءة.', 'No unread mail.')
          : _t('صندوق الوارد فارغ.', 'Your inbox is empty.'),
      'starred' => _t('لا توجد رسائل مميّزة بنجمة.', 'No starred mail.'),
      'sent' => _t('لم ترسل أي رسائل بعد.', 'You have not sent any mail yet.'),
      'drafts' => _t('لا توجد مسودات.', 'No drafts.'),
      _ => _t('سلة المحذوفات فارغة.', 'Trash is empty.'),
    };
  }

  Widget _mailRow(MailSummary row) {
    final open = _openMessageId == row.messageId;
    final selected = _selected.contains(row.messageId);
    return Material(
      color: open
          ? DesktopTokens.raised
          : selected
          ? DesktopTokens.overlay
          : Colors.transparent,
      child: InkWell(
        onTap: () => _openMessage(row.messageId),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Checkbox(
                value: selected,
                visualDensity: VisualDensity.compact,
                side: const BorderSide(color: DesktopTokens.hairline),
                activeColor: DesktopTokens.accent,
                onChanged: (_) => setState(() {
                  if (selected) {
                    _selected.remove(row.messageId);
                  } else {
                    _selected.add(row.messageId);
                  }
                }),
              ),
              if (!row.isDraft)
                CommIconButton(
                  icon: row.isStarred ? Icons.star : Icons.star_outline,
                  tooltip: row.isStarred ? _t('مميّزة بنجمة', 'Starred') : _t('تمييز بنجمة', 'Star'),
                  selected: row.isStarred,
                  onPressed: () => _toggleStar(row),
                ),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!row.isRead)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsetsDirectional.only(end: 6),
                            decoration: const BoxDecoration(
                              color: DesktopTokens.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        if (row.isDraft) ...[
                          CommChip(_t('مسودة', 'Draft'), tone: CommTone.warn),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            _peopleLine(row),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: row.isRead ? DesktopTokens.secondary : DesktopTokens.ink,
                              fontSize: 12.5,
                              fontWeight: row.isRead ? FontWeight.w400 : FontWeight.w700,
                            ),
                          ),
                        ),
                        if (row.threadCount > 1) ...[
                          const SizedBox(width: 6),
                          CommChip('${row.threadCount}', tone: CommTone.neutral),
                        ],
                        const SizedBox(width: 8),
                        Text(
                          commWhen(row.date, arabic: _arabic),
                          style: const TextStyle(color: DesktopTokens.meta, fontSize: 11),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: row.subject.isEmpty ? _t('(بدون موضوع)', '(no subject)') : row.subject,
                                  style: TextStyle(
                                    color: DesktopTokens.ink,
                                    fontSize: 13.5,
                                    fontWeight: row.isRead ? FontWeight.w600 : FontWeight.w800,
                                  ),
                                ),
                                if (row.snippet.isNotEmpty)
                                  TextSpan(
                                    text: ' — ${row.snippet}',
                                    style: const TextStyle(color: DesktopTokens.meta, fontSize: 12),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (row.attachmentCount > 0) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.attach_file, size: 14, color: DesktopTokens.meta),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _peopleLine(MailSummary row) {
    if (_folder == 'sent') {
      final names = row.to.map((p) => p.name).join(', ');
      return names.isEmpty ? _t('(بدون مستلمين)', '(no recipients)') : names;
    }
    return row.sender?.name ?? '—';
  }

  Widget _pager(MailPageData data) {
    final from = (_page - 1) * _pageSize + 1;
    final to = (_page - 1) * _pageSize + data.items.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Row(
        children: [
          Text(
            _t('$from–$to من ${data.total}', '$from–$to of ${data.total}'),
            style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
          ),
          const Spacer(),
          CommIconButton(
            icon: Icons.chevron_left,
            tooltip: _t('الأحدث', 'Newer'),
            onPressed: _page <= 1
                ? null
                : () {
                    setState(() => _page -= 1);
                    _load();
                  },
          ),
          CommIconButton(
            icon: Icons.chevron_right,
            tooltip: _t('الأقدم', 'Older'),
            onPressed: _page * _pageSize >= data.total
                ? null
                : () {
                    setState(() => _page += 1);
                    _load();
                  },
          ),
        ],
      ),
    );
  }

  Widget _readerPane() {
    final thread = _thread;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DesktopTokens.raised,
        border: Border.all(color: DesktopTokens.cardRim),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: thread == null
          ? CommEmpty(
              eyebrow: '',
              title: _t('اختار رسالة لقراءتها.', 'Select a message to read it.'),
              icon: Icons.mail_outline,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          thread.subject.isEmpty ? _t('(بدون موضوع)', '(no subject)') : thread.subject,
                          style: const TextStyle(
                            color: DesktopTokens.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            fontVariations: [FontVariation.weight(800)],
                          ),
                        ),
                      ),
                      ..._readerActions(thread),
                      CommIconButton(
                        icon: Icons.close,
                        tooltip: _t('إغلاق', 'Close'),
                        onPressed: () => setState(() {
                          _thread = null;
                          _openMessageId = null;
                        }),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: DesktopTokens.hairline),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
                    children: [
                      for (final message in thread.messages) _messageCard(message, thread),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  List<Widget> _readerActions(MailThreadData thread) {
    final focus = thread.messages.firstWhere(
      (m) => m.messageId == thread.focusMessageId,
      orElse: () => thread.messages.first,
    );
    final ids = [for (final message in thread.messages) message.messageId];
    if (focus.isTrashed) {
      return [
        CommIconButton(
          icon: Icons.restore_from_trash_outlined,
          tooltip: _t('استعادة', 'Restore'),
          onPressed: _busy ? null : () => _action(ids, 'restore'),
        ),
        CommIconButton(
          icon: Icons.delete_forever_outlined,
          tooltip: _t('حذف نهائي', 'Delete forever'),
          danger: true,
          onPressed: _busy ? null : () => _deleteForever(ids),
        ),
      ];
    }
    return [
      CommIconButton(
        icon: focus.isStarred ? Icons.star : Icons.star_outline,
        tooltip: focus.isStarred ? _t('مميّزة بنجمة', 'Starred') : _t('تمييز بنجمة', 'Star'),
        selected: focus.isStarred,
        onPressed: _busy ? null : () => _action([focus.messageId], focus.isStarred ? 'unstar' : 'star'),
      ),
      CommIconButton(
        icon: Icons.mark_email_unread_outlined,
        tooltip: _t('تمييز كغير مقروءة', 'Mark as unread'),
        onPressed: _busy ? null : () => _action(ids, 'unread'),
      ),
      CommIconButton(
        icon: Icons.delete_outline,
        tooltip: _t('نقل إلى سلة المحذوفات', 'Move to Trash'),
        danger: true,
        onPressed: _busy ? null : () => _trash(ids),
      ),
    ];
  }

  Widget _messageCard(MailDetail message, MailThreadData thread) {
    final expanded = _expanded.contains(message.messageId);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: DesktopTokens.raised,
        border: Border.all(color: DesktopTokens.cardEdge),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
            onTap: () => setState(() {
              if (expanded) {
                _expanded.remove(message.messageId);
              } else {
                _expanded.add(message.messageId);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: DesktopTokens.accentSoft,
                    child: Text(
                      _initials(message.sender?.name ?? '?'),
                      style: const TextStyle(color: DesktopTokens.accent, fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              message.sender?.name ?? '—',
                              style: const TextStyle(color: DesktopTokens.ink, fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                            if (message.isDraft) ...[
                              const SizedBox(width: 6),
                              CommChip(_t('مسودة', 'Draft'), tone: CommTone.warn),
                            ],
                          ],
                        ),
                        if (message.sender?.email != null)
                          Text(
                            message.sender!.email!,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
                          ),
                        if (expanded)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              _recipientsLine(message),
                              style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
                            ),
                          )
                        else
                          Text(
                            _preview(message.body),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    commWhen(message.date, arabic: _arabic),
                    style: const TextStyle(color: DesktopTokens.meta, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1, color: DesktopTokens.hairline),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: SelectableText(
                message.body,
                style: const TextStyle(color: DesktopTokens.ink, fontSize: 13.5, height: 1.7),
              ),
            ),
            if (message.attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final attachment in message.attachments)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: DesktopTokens.overlay,
                          border: Border.all(color: DesktopTokens.hairline),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.attach_file, size: 14, color: DesktopTokens.secondary),
                            const SizedBox(width: 6),
                            Text(
                              attachment.filename,
                              style: const TextStyle(color: DesktopTokens.ink, fontSize: 12),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              mailFileSize(attachment.sizeBytes),
                              style: const TextStyle(color: DesktopTokens.meta, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(
                children: [
                  if (message.isDraft)
                    _smallButton(
                      _t('متابعة التحرير', 'Continue editing'),
                      Icons.edit_outlined,
                      () => _startCompose(mode: 'draft', source: message),
                    )
                  else if (!message.isTrashed) ...[
                    _smallButton(_t('رد', 'Reply'), Icons.reply_outlined, () => _startCompose(mode: 'reply', source: message)),
                    const SizedBox(width: 8),
                    if (message.to.length + message.cc.length > 1) ...[
                      _smallButton(
                        _t('رد على الكل', 'Reply all'),
                        Icons.reply_all_outlined,
                        () => _startCompose(mode: 'replyAll', source: message),
                      ),
                      const SizedBox(width: 8),
                    ],
                    _smallButton(
                      _t('إعادة توجيه', 'Forward'),
                      Icons.forward_outlined,
                      () => _startCompose(mode: 'forward', source: message),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _recipientsLine(MailDetail message) {
    final to = message.to.map((p) => p.name).join(', ');
    final cc = message.cc.map((p) => p.name).join(', ');
    final bcc = message.bcc.map((p) => p.name).join(', ');
    final parts = <String>[
      if (to.isNotEmpty) '${_t('إلى', 'to')} $to',
      if (cc.isNotEmpty) '${_t('نسخة', 'cc')} $cc',
      if (bcc.isNotEmpty) '${_t('نسخة مخفية', 'bcc')} $bcc',
    ];
    return parts.join(' · ');
  }

  String _preview(String body) {
    final oneLine = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return oneLine.length <= 120 ? oneLine : '${oneLine.substring(0, 120)}…';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first;
    return '${parts.first.characters.first}${parts.last.characters.first}';
  }

  Widget _smallButton(String label, IconData icon, VoidCallback onPressed) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      foregroundColor: DesktopTokens.ink,
      side: const BorderSide(color: DesktopTokens.hairline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      textStyle: commTextStyle(context, size: 12.5, weight: FontWeight.w600),
    ),
    onPressed: onPressed,
    icon: Icon(icon, size: 15),
    label: Text(label),
  );

  Widget _toastBar() => Material(
    color: DesktopTokens.overlay,
    borderRadius: BorderRadius.circular(12),
    elevation: 8,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_toast!, style: const TextStyle(color: DesktopTokens.ink, fontSize: 12.5)),
          if (_undo != null)
            TextButton(
              onPressed: () {
                final undo = _undo;
                setState(() {
                  _toast = null;
                  _undo = null;
                });
                undo?.call();
              },
              child: Text(_t('تراجع', 'Undo'), style: const TextStyle(fontSize: 12.5)),
            ),
          CommIconButton(
            icon: Icons.close,
            tooltip: _t('إغلاق', 'Close'),
            onPressed: () => setState(() {
              _toast = null;
              _undo = null;
            }),
          ),
        ],
      ),
    ),
  );

  // ------------------------------------------------------------- compose UI

  Widget _composeWindow(_Compose compose) {
    final title = switch (compose.mode) {
      'reply' || 'replyAll' => _t('رد', 'Reply'),
      'forward' => _t('إعادة توجيه', 'Forward'),
      'draft' => _t('مسودة', 'Draft'),
      _ => _t('رسالة جديدة', 'New message'),
    };
    final maximized = compose.maximized;
    final minimized = compose.minimized;
    return Material(
      color: DesktopTokens.overlay,
      borderRadius: BorderRadius.circular(DesktopTokens.radiusSheet),
      elevation: 14,
      child: SizedBox(
        width: maximized ? 980 : 468,
        height: minimized ? 48 : (maximized ? 640 : 486),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 8),
              child: Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: DesktopTokens.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      compose.status ?? '',
                      style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
                    ),
                  ),
                  // The web's three window controls: minimise to the header,
                  // full screen, and save & close.
                  CommIconButton(
                    icon: minimized ? Icons.open_in_full : Icons.remove,
                    tooltip: minimized ? _t('توسيع', 'Expand') : _t('تصغير', 'Minimize'),
                    onPressed: () => setState(() => compose.minimized = !compose.minimized),
                  ),
                  CommIconButton(
                    icon: maximized ? Icons.close_fullscreen : Icons.open_in_full,
                    tooltip: maximized
                        ? _t('الخروج من ملء الشاشة', 'Exit full screen')
                        : _t('ملء الشاشة', 'Full screen'),
                    onPressed: () => setState(() {
                      compose.maximized = !compose.maximized;
                      compose.minimized = false;
                    }),
                  ),
                  CommIconButton(
                    icon: Icons.close,
                    tooltip: _t('حفظ وإغلاق', 'Save & close'),
                    onPressed: () => setState(() => _compose = null),
                  ),
                ],
              ),
            ),
            if (minimized) const SizedBox.shrink() else ...[
            const Divider(height: 1, color: DesktopTokens.hairline),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _recipientRow(_t('إلى', 'To'), compose.to, 'to', compose),
                    if (compose.showCc) _recipientRow(_t('نسخة', 'Cc'), compose.cc, 'cc', compose),
                    if (compose.showBcc) _recipientRow(_t('نسخة مخفية', 'Bcc'), compose.bcc, 'bcc', compose),
                    if (!compose.showCc || !compose.showBcc)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Row(
                          children: [
                            if (!compose.showCc)
                              TextButton(
                                onPressed: () => setState(() => compose.showCc = true),
                                child: const Text('Cc', style: TextStyle(fontSize: 11.5)),
                              ),
                            if (!compose.showBcc)
                              TextButton(
                                onPressed: () => setState(() => compose.showBcc = true),
                                child: const Text('Bcc', style: TextStyle(fontSize: 11.5)),
                              ),
                          ],
                        ),
                      ),
                    if (_directoryFor.isNotEmpty) _directoryResults(compose),
                    const SizedBox(height: 6),
                    CommField(
                      controller: compose.subjectField,
                      hint: _t('الموضوع', 'Subject'),
                      height: 38,
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: TextField(
                        controller: compose.bodyField,
                        maxLines: null,
                        expands: true,
                        textAlignVertical: TextAlignVertical.top,
                        style: const TextStyle(color: DesktopTokens.ink, fontSize: 13.5, height: 1.6),
                        decoration: const InputDecoration(
                          filled: true,
                          fillColor: DesktopTokens.sunken,
                          hintText: 'اكتب رسالتك…',
                          hintStyle: TextStyle(color: DesktopTokens.meta, fontSize: 13),
                          contentPadding: EdgeInsets.all(12),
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
                    if (compose.attachments.isNotEmpty || compose.uploading.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final file in compose.attachments)
                              InputChip(
                                avatar: const Icon(Icons.attach_file, size: 14, color: DesktopTokens.secondary),
                                label: Text(
                                  '${file.filename} (${mailFileSize(file.sizeBytes)})',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                backgroundColor: DesktopTokens.raised,
                                side: const BorderSide(color: DesktopTokens.hairline),
                                onDeleted: () => _removeAttachment(compose, file.attachmentId, file.filename),
                                deleteIconColor: DesktopTokens.meta,
                              ),
                            for (final name in compose.uploading)
                              InputChip(
                                avatar: const Icon(Icons.attach_file, size: 14, color: DesktopTokens.meta),
                                label: Text(name, style: const TextStyle(fontSize: 11.5)),
                                backgroundColor: DesktopTokens.sunken,
                                side: const BorderSide(color: DesktopTokens.hairline),
                              ),
                          ],
                        ),
                      ),
                    if (compose.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          compose.error!,
                          style: const TextStyle(color: DesktopTokens.danger, fontSize: 11.5),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: DesktopTokens.hairline),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: DesktopTokens.accent,
                      foregroundColor: DesktopTokens.onAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      textStyle: commTextStyle(context, weight: FontWeight.w700, size: 12.5),
                    ),
                    onPressed: compose.sending ? null : _send,
                    icon: const Icon(Icons.send_outlined, size: 15),
                    label: Text(compose.sending ? _t('جارٍ الإرسال…', 'Sending…') : _t('إرسال', 'Send')),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: compose.saving ? null : _saveDraft,
                    child: Text(_t('حفظ كمسودة', 'Save draft'), style: const TextStyle(fontSize: 12.5)),
                  ),
                  const SizedBox(width: 4),
                  CommIconButton(
                    icon: Icons.attach_file,
                    tooltip: _t('إرفاق ملفات', 'Attach files'),
                    onPressed: compose.sending ? null : () => _attachFiles(compose),
                  ),
                  const Spacer(),
                  CommIconButton(
                    icon: Icons.notes_outlined,
                    tooltip: _t('توقيعك', 'Your signature'),
                    selected: _signature.isNotEmpty,
                    onPressed: () => _editSignature(compose),
                  ),
                  const SizedBox(width: 4),
                  // The web ends the footer with the trash that throws the
                  // draft away; it sits apart from Save draft on purpose.
                  CommIconButton(
                    icon: Icons.delete_outline,
                    tooltip: _t('تجاهل المسودة', 'Discard draft'),
                    danger: true,
                    onPressed: compose.sending ? null : () => _discardDraft(compose),
                  ),
                ],
              ),
            ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _recipientRow(String label, List<MailPerson> people, String field, _Compose compose) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 54,
            child: Text(label, style: const TextStyle(color: DesktopTokens.meta, fontSize: 12)),
          ),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final person in people)
                  InputChip(
                    label: Text(person.name, style: const TextStyle(fontSize: 11.5)),
                    backgroundColor: DesktopTokens.raised,
                    side: const BorderSide(color: DesktopTokens.hairline),
                    onDeleted: () => setState(() => people.remove(person)),
                    deleteIconColor: DesktopTokens.meta,
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 14, color: DesktopTokens.secondary),
                  label: Text(_t('إضافة', 'Add'), style: const TextStyle(fontSize: 11.5)),
                  backgroundColor: DesktopTokens.column,
                  side: const BorderSide(color: DesktopTokens.hairline),
                  onPressed: () => _searchDirectory('', field),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _directoryResults(_Compose compose) {
    final list = _directory;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      constraints: const BoxConstraints(maxHeight: 138),
      decoration: BoxDecoration(
        color: DesktopTokens.sunken,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: CommField(
                    controller: compose.directoryQuery,
                    hint: _t('الاسم أو عنوان البريد الإلكتروني', 'Name or email address'),
                    prefixIcon: Icons.search,
                    height: 34,
                    onChanged: (value) => _searchDirectory(value, _directoryFor),
                  ),
                ),
                CommIconButton(
                  icon: Icons.close,
                  tooltip: _t('إغلاق', 'Close'),
                  onPressed: () => setState(() => _directoryFor = ''),
                ),
              ],
            ),
          ),
          Flexible(
            child: list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      _t('لا يوجد موظف مطابق.', 'No matches'),
                      style: const TextStyle(color: DesktopTokens.meta, fontSize: 11.5),
                    ),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final entry in list)
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                final target = switch (_directoryFor) {
                                  'cc' => compose.cc,
                                  'bcc' => compose.bcc,
                                  _ => compose.to,
                                };
                                if (!target.any((p) => p.userId == entry.userId)) {
                                  target.add(entry.asPerson);
                                }
                                _directoryFor = '';
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      entry.name,
                                      style: const TextStyle(color: DesktopTokens.ink, fontSize: 12.5),
                                    ),
                                  ),
                                  if (entry.jobTitle != null)
                                    Text(
                                      entry.jobTitle!,
                                      style: const TextStyle(color: DesktopTokens.meta, fontSize: 11),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _editSignature(_Compose compose) async {
    final controller = TextEditingController(text: _signature);
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: DesktopTokens.overlay,
        title: Text(_t('توقيعك', 'Your signature'), style: const TextStyle(fontSize: 15)),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: controller,
            maxLines: 4,
            style: const TextStyle(color: DesktopTokens.ink, fontSize: 13),
            decoration: InputDecoration(
              hintText: _t('بيتضاف لآخر الرسائل الجديدة', 'Added to the end of new mail'),
              hintStyle: const TextStyle(color: DesktopTokens.meta, fontSize: 12),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DesktopTokens.accent,
              foregroundColor: DesktopTokens.onAccent,
            ),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(_t('احفظ', 'Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null || !mounted) return;
    setState(() {
      _signature = saved;
      compose.status = _t('اتحفظ التوقيع', 'Signature saved');
    });
  }
}

/// Everything one compose window holds. Kept as a class so closing the window
/// is one assignment and a half-typed letter cannot leak into the next one.
class _Compose {
  _Compose({required this.mode});

  final String mode;
  final subjectField = TextEditingController();
  final bodyField = TextEditingController();
  final directoryQuery = TextEditingController();
  final to = <MailPerson>[];
  final cc = <MailPerson>[];
  final bcc = <MailPerson>[];
  bool showCc = false;
  bool showBcc = false;
  bool sending = false;
  bool saving = false;

  /// The web's compose window has three states: open, minimised to its
  /// header, and full screen. They are the window's, not the mailbox's.
  bool minimized = false;
  bool maximized = false;

  /// Files already on the saved draft, and the ones being sent right now.
  /// The web uploads each file to the draft it belongs to, so an attachment
  /// lives on the server before the message is sent.
  final attachments = <({int attachmentId, String filename, int sizeBytes})>[];
  final uploading = <String>[];
  int? inReplyTo;
  int? forwardOf;
  int? draftId;
  int? existingDraftId;
  String? status;
  String? error;

  String bodyWithSignature(String signature) {
    final text = bodyField.text;
    if (signature.isEmpty) return text;
    return '$text\n\n--\n$signature';
  }

  void dispose() {
    subjectField.dispose();
    bodyField.dispose();
    directoryQuery.dispose();
  }
}
