import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../board_posts.dart';
import '../design/desktop_tokens.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/status_banner.dart';
import '../widgets/leave_request.dart';
import 'board_card.dart';
import 'board_pipeline.dart';
import 'offline/offline_copy.dart';
import 'offline/offline_notice.dart';
import 'board_wide_card.dart';
import 'board_role_gate.dart';
import 'post_files.dart';
import 'board_data.dart';

class BoardScreen extends StatefulWidget {
  const BoardScreen({
    super.key,
    required this.app,
    this.data,
    this.showLegacyAppBar = true,
  });
  final AppState app;
  final BoardData? data;
  // Leave the current global controls intact until the shell owner replaces
  // them. That shell can render this page body without a duplicate app bar.
  final bool showLegacyAppBar;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  static const _columnWidth = 344.0;
  static const _gap = 12.0;
  static const _monthWidth = 44.0;
  static const _monthGap = 8.0;
  // The signed-in web reference draws every column at one height and scrolls
  // the cards inside it, so the board does not grow with the longest column.
  static const _columnHeight = 336.0;
  final _scroll = ScrollController();
  final _busy = <int>{};
  bool _monthsOpen = false;
  int? _activeStage;
  AppState get app => widget.app;
  BoardRoleGate get role =>
      BoardRoleGate(tier: app.canonicalTier, coordinatorPlus: app.isCoordinatorPlus);
  BoardData? get data => widget.data;
  bool get ar => Directionality.of(context) == TextDirection.rtl;
  // The section is the Work Station on the web; the board inside it carries
  // no heading of its own beyond that name and the project.
  String get _boardTitle => ar ? Ar.workStation : 'Work Station';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _stillHere(int id, (int?, String?) scope, BoardData? gateway) =>
      mounted &&
      identical(data, gateway) &&
      (gateway?.activeProject?.id, gateway?.activeMonth?.id) == scope &&
      (gateway?.cards.any((post) => post.postId == id) ?? false);

  String get _failed => ar
      ? 'الإجراء ما تمّش.'
      : 'Could not save. Check the connection and try again.';

  /// The server's own reason when the board sent one (a 403, a 409 that says
  /// which conflict, a 422 that names the missing performer), and the plain
  /// fallback only when there is nothing to say. The generic sentence was the
  /// same for every refusal, so a card that could not move and a network that
  /// was down read identically (2026-12-19).
  String _reason(Object error) {
    final raw = error is StateError ? '${error.message}'.trim() : '';
    if (raw.isEmpty || raw.startsWith('refused:')) return _failed;
    return raw;
  }

  void _tell(String words) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(words)));
  }

  Future<T?> _choose<T>(
    String title,
    List<T> options,
    String Function(T) label, {
    String? whenEmpty,
  }) {
    if (options.isEmpty) {
      // One refusal per condition, in the words the web and the phone use:
      // "no options available" told him nothing about why there were none.
      _tell(whenEmpty ?? (ar ? 'اختار اسم الأول.' : 'Pick a name first.'));
      return Future.value(null);
    }
    return showDialog<T>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(title),
        children: [
          for (final item in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(item),
              child: Text(label(item)),
            ),
        ],
      ),
    );
  }

  Future<void> _assign(BoardPost task) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canAssign(task.postId) ||
        !_busy.add(task.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      final stages = await gateway.assignmentStages(task.postId);
      if (!_stillHere(task.postId, scope, gateway)) return;
      final stage = await _choose(
        ar
            ? 'إسناد إلى مرحلة: اختار المرحلة'
            : 'Assign to a stage: choose the stage',
        stages,
        (stage) => stage.peopleCount == null
            ? stage.label
            : ar
            ? '${stage.label} (${stage.peopleCount} شغالين في المرحلة دي)'
            : '${stage.label} (${stage.peopleCount} people in this stage)',
        whenEmpty: ar
            ? 'مفيش مرحلة شغل بعد الكارت ده.'
            : 'There is no work stage after this card.',
      );
      if (stage == null || !_stillHere(task.postId, scope, gateway)) return;
      final people = await gateway.departmentPeople(task.postId, stage.id);
      if (!_stillHere(task.postId, scope, gateway)) return;
      final person = await _choose(
        ar
            ? '${stage.label}: مين هيشتغلها؟'
            : '${stage.label}: who will work on it?',
        people,
        (person) => person.name,
        whenEmpty: ar
            ? 'مفيش حد شغال في المرحلة دي لسه. ضيف موظفين الأول.'
            : 'Nobody works this stage yet. Add employees first.',
      );
      if (person == null ||
          !_stillHere(task.postId, scope, gateway) ||
          !gateway.canAssign(task.postId)) {
        return;
      }
      final confirmed = await gateway.assign(task.postId, stage.id, person.id);
      if (!_stillHere(task.postId, scope, gateway)) return;
      // The same sentence as the web and the phone: the person, the stage the
      // name went to, and the fact that the card has not moved.
      _tell(
        ar
            ? 'مسند لـ ${confirmed.name} على مرحلة ${confirmed.stageLabel ?? stage.label}. الكارت فضل مكانه.'
            : 'Assigned to ${confirmed.name} on ${confirmed.stageLabel ?? stage.label}. The card stays where it is.',
      );
    } catch (e) {
      if (_stillHere(task.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(task.postId);
    }
  }

  BoardDropTarget? _dragDestination(BoardPost post) {
    if (!kBoardDragEnabled || _busy.contains(post.postId)) return null;
    final gateway = data;
    if (gateway == null) return null;
    return gateway.dragTarget(post);
  }

  bool _acceptsDrop(BoardPost post, BoardDropTarget target) {
    if (!kBoardDragEnabled || _busy.contains(post.postId)) return false;
    final gateway = data;
    if (gateway == null) return false;
    return gateway.acceptsDrop(post, target);
  }

  Future<void> _drop(BoardPost post, BoardDropTarget target) async {
    final gateway = data;
    if (gateway == null ||
        !_acceptsDrop(post, target) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      final publishing = target.kind == BoardDropKind.publish;
      final label = publishing
          ? (ar ? 'تم النشر' : 'Published')
          : gateway.stages
                .where((stage) => stage.id == target.stageId)
                .firstOrNull
                ?.label;
      if (label == null) return;
      final confirmed = await _choose(
        publishing
            ? (ar ? 'نشر الكارت؟' : 'Publish post?')
            : (ar ? 'نقل إلى مرحلة: اختار المرحلة' : 'Move to: pick the stage'),
        [label],
        (choice) => choice,
      );
      if (confirmed == null ||
          !_stillHere(post.postId, scope, gateway) ||
          !gateway.acceptsDrop(post, target)) {
        return;
      }
      // The immutable post snapshot carries the starting stage and status.
      // The gateway must recheck the exact operation on the server atomically.
      await gateway.drop(post, target);
    } catch (_) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_failed);
    } finally {
      _busy.remove(post.postId);
    }
  }

  Future<void> _move(BoardPost post) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canMove(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      final choices = await gateway.moveStages(post.postId);
      if (!_stillHere(post.postId, scope, gateway)) return;
      final stage = await _choose(
        ar ? 'نقل إلى مرحلة: اختار المرحلة' : 'Move to: pick the stage',
        choices,
        (value) => value.label,
        whenEmpty: ar
            ? 'الكارت في آخر مرحلة. مفيش مرحلة بعده.'
            : 'The card is on the last stage. There is no stage after it.',
      );
      if (stage == null ||
          !_stillHere(post.postId, scope, gateway) ||
          !gateway.canMove(post.postId)) {
        return;
      }
      await gateway.move(post.postId, stage.id);
      if (!_stillHere(post.postId, scope, gateway)) return;
      // Move used to succeed in silence: the card was in another column and
      // nothing said so (2026-12-19). Review belongs to management; every other
      // stage is named.
      final review = stage.label.trim().toLowerCase() == 'review' ||
          stage.label.trim() == 'مراجعة';
      _tell(
        review
            ? (ar ? 'راح للمراجعة مع الإدارة.' : 'Moved to Review, with management.')
            : (ar ? 'اتنقل لـ ${stage.label}.' : 'Moved to ${stage.label}.'),
      );
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  Future<void> _create(BoardStage stage) async {
    final gateway = data;
    if (!stage.isContent ||
        gateway == null ||
        !role.canCreateContent ||
        !gateway.canCreate(stage.id)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    var title = '';
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ar ? 'كارت جديد' : 'New card'),
        content: TextField(
          autofocus: true,
          onChanged: (value) => title = value,
          decoration: InputDecoration(labelText: ar ? 'عنوان الكارت' : 'Card title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (title.trim().isNotEmpty) Navigator.of(ctx).pop(title.trim());
            },
            child: Text(ar ? 'أضف' : 'Add'),
          ),
        ],
      ),
    );
    if (value == null ||
        !mounted ||
        !identical(data, gateway) ||
        scope != (gateway.activeProject?.id, gateway.activeMonth?.id) ||
        !role.canCreateContent ||
        !gateway.canCreate(stage.id)) {
      return;
    }
    try {
      await gateway.createContent(stage.id, value);
    } catch (_) {
      if (mounted) _tell(_failed);
    }
  }

  ({BoardData gateway, (int?, String?) scope, int postId})? _openedPost;

  void _open(BoardPost post) {
    final gateway = data;
    final scope = (gateway?.activeProject?.id, gateway?.activeMonth?.id);
    if (gateway == null || !_stillHere(post.postId, scope, gateway)) return;
    setState(
      () => _openedPost = (gateway: gateway, scope: scope, postId: post.postId),
    );
  }

  Widget _bodyWithPostDetails() {
    final opened = _openedPost;
    final current =
        opened != null &&
            _stillHere(opened.postId, opened.scope, opened.gateway)
        ? opened.gateway.cards
              .where((row) => row.postId == opened.postId)
              .firstOrNull
        : null;
    if (current == null || opened == null) return _boardBody();
    final gateway = opened.gateway;
    return Stack(
      alignment: Alignment.center,
      children: [
        _boardBody(),
        Positioned.fill(
          child: ModalBarrier(
            color: Colors.black54,
            dismissible: true,
            onDismiss: () => setState(() => _openedPost = null),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height - 36,
            ),
            child: BoardWideCard(
              // One panel per post: its fields are seeded once, so a panel
              // reused for another card would show the last card's text.
              key: ValueKey('board-wide-${current.postId}'),
              post: current,
              ar: ar,
              projectLabel: gateway.activeProject?.name,
              details: gateway.details(current.postId),
              columnLabel: _columnLabelOf(current),
              files: current.live?.files ?? const [],
              fileAccess: PostFileAccess(
                url: app.fileUrl,
                headers: app.fileHeaders,
                save: app.downloadFile,
              ),
              onSave: gateway.canSavePost(current.postId)
                  ? (draft) => _save(current, draft)
                  : null,
              onSkip: () => setState(() => _openedPost = null),
            ),
          ),
        ),
      ],
    );
  }

  /// The column the card stands in, named as its header names it.
  String? _columnLabelOf(BoardPost post) {
    final gateway = data;
    if (gateway == null) return null;
    if (post.status == 'Completed' || post.status == 'Published') {
      return ar ? 'تم النشر' : 'Published';
    }
    for (final stage in gateway.stages) {
      if (stage.stageInstanceIds.contains(post.columnStageId)) return stage.label;
    }
    return null;
  }

  void _jump(double offset) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      offset.clamp(0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([app, data]),
    builder: (context, _) => Scaffold(
      appBar: widget.showLegacyAppBar
          ? AppBar(
              title: Row(
                children: [
                  Text(
                    _boardTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 14),
                  _Pill(
                    text: app.online ? (ar ? Ar.online : 'Online') : (ar ? Ar.offline : 'Offline'),
                    color: app.online ? ErpTheme.green : ErpTheme.red,
                  ),
                  const SizedBox(width: 8),
                  if (app.queued > 0)
                    _Pill(
                      text: '${app.queued} ${ar ? Ar.queued : 'waiting to sync'}',
                      color: ErpTheme.amber,
                    ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: ar ? Ar.requestLeave : 'Leave',
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => Dialog(
                      backgroundColor: ErpTheme.card,
                      child: SizedBox(
                        width: 720,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: LeaveRequestPanel(app: app),
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.event_busy_outlined, size: 19),
                ),
                IconButton(
                  tooltip: ar ? Ar.listView : 'List view',
                  onPressed: () => app.showList(),
                  icon: const Icon(Icons.view_list_outlined, size: 19),
                ),
                IconButton(
                  tooltip: ar ? Ar.syncNow : 'Sync now',
                  onPressed: app.busy ? null : () => app.syncNow(),
                  icon: app.busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync, size: 19),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Center(
                    child: Text(
                      app.userName,
                      style: const TextStyle(
                        color: ErpTheme.dim,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'signout') app.signOut();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'signout', child: Text(ar ? Ar.signOut : 'Sign out')),
                  ],
                ),
              ],
            )
          : null,
      body: _bodyWithPostDetails(),
    ),
  );

  String get _emptyMessage => switch (data?.viewState) {
    BoardViewState.forbidden =>
      ar
          ? 'مش من صلاحياتك تعمل الإجراء ده.'
          : 'You are not allowed to do this.',
    BoardViewState.loading =>
      ar ? 'بنحمّل اللوحة...' : 'Loading the board...',
    // The offline line is not here: it is the amber notice, drawn below, with
    // the same words as every other screen.
    BoardViewState.offline => '',
    // Nothing has been tried yet when this is the state: the board has not
    // loaded, which is not the same as the server refusing it.
    BoardViewState.unavailable ||
    null => ar ? 'اللوحة لسه ما اتحمّلتش.' : 'The board has not loaded yet.',
    // The web has no board-wide empty line: the column already says it.
    BoardViewState.ready => '',
  };

  Widget _boardBody() {
    final stages = data?.stages ?? const <BoardStage>[];
    final known = {for (final stage in stages) stage.id};
    final byStage = <int?, List<BoardPost>>{};
    final published = <BoardPost>[];
    for (final post in data?.cards ?? const <BoardPost>[]) {
      if (post.status == 'Completed' || post.status == 'Published') {
        published.add(post);
        continue;
      }
      final column = stages
          .where((s) => s.stageInstanceIds.contains(post.columnStageId))
          .toList();
      byStage
          .putIfAbsent(column.length == 1 ? column.single.id : null, () => [])
          .add(post);
    }
    final orphans = byStage[null] ?? const [];
    final showPublished = stages.isNotEmpty || published.isNotEmpty;
    final active =
        (known.contains(_activeStage) ? _activeStage : null) ??
        (stages.where((stage) => stage.isContent).firstOrNull?.id ??
            stages.firstOrNull?.id);
    final months = data?.months ?? const <BoardMonth>[];
    final project = data?.activeProject;
    final monthLabel = data?.activeMonth?.label;
    final monthText = ar ? 'الشهور' : 'Months';
    final monthStrip = monthLabel == null
        ? monthText
        : '$monthText · $monthLabel';

    return DecoratedBox(
      decoration: const BoxDecoration(color: DesktopTokens.canvas),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(40, 56, 40, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _boardTitle,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: DesktopTokens.ink,
              ),
            ),
            if (project != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: PopupMenuButton<int>(
                  key: const ValueKey('board-project-picker'),
                  tooltip: ar ? 'كل المشاريع' : 'All projects',
                  color: DesktopTokens.raised,
                  offset: const Offset(0, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: DesktopTokens.cardEdge),
                  ),
                  onSelected: (id) {
                    data?.selectProject(id);
                    setState(() => _activeStage = null);
                    _jump(0);
                  },
                  itemBuilder: (_) => [
                    for (final p in data?.projects ?? const <BoardProject>[])
                      PopupMenuItem(
                        value: p.id,
                        child: Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 13,
                            color: DesktopTokens.ink,
                          ),
                        ),
                      ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          project.name,
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: DesktopTokens.ink,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down, size: 17),
                      ],
                    ),
                  ),
                ),
              ),
            SizedBox(height: ar ? 28 : 8),
            const Divider(height: 1, color: DesktopTokens.hairline),
            if (app.error != null) StatusBanner(text: arAppMessage(app.error)),
            const SizedBox(height: 26),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  BoardPill(
                    text: ar ? '›' : '‹',
                    squared: true,
                    onTap: () {
                      if (_scroll.hasClients) {
                        _jump(_scroll.offset - _columnWidth - _gap);
                      }
                    },
                  ),
                  BoardPill(
                    text: ar ? '‹' : '›',
                    squared: true,
                    onTap: () {
                      if (_scroll.hasClients) {
                        _jump(_scroll.offset + _columnWidth + _gap);
                      }
                    },
                  ),
                  // The web keeps this pill gold whether the tree is open or
                  // closed: it is the month filter, and the stage pill beside
                  // it marks the column in view.
                  BoardPill(
                    key: const ValueKey('board-months-pill'),
                    text: '$monthText ${_monthsOpen ? '⌄' : '›'}',
                    active: true,
                    onTap: () => setState(() => _monthsOpen = !_monthsOpen),
                  ),
                  for (final (index, stage) in stages.indexed)
                    BoardPill(
                      key: ValueKey('stage-pill-${stage.id}'),
                      text: stage.label,
                      active: active == stage.id,
                      onTap: () {
                        setState(() => _activeStage = stage.id);
                        _jump(index * (_columnWidth + _gap));
                      },
                    ),
                  if (showPublished)
                    BoardPill(
                      key: const ValueKey('stage-pill-published'),
                      text: ar ? 'تم النشر' : 'Published',
                      onTap: () {
                        if (_scroll.hasClients &&
                            _scroll.position.hasContentDimensions) {
                          _jump(_scroll.position.maxScrollExtent);
                        }
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final count =
                    stages.length +
                    (orphans.isEmpty ? 0 : 1) +
                    (showPublished ? 1 : 0);
                final boardWidth =
                    _monthWidth + _monthGap + count * (_columnWidth + _gap);
                return AnimatedBuilder(
                  animation: _scroll,
                  builder: (context, _) {
                    final position =
                        _scroll.hasClients &&
                            _scroll.position.hasContentDimensions
                        ? _scroll.position
                        : null;
                    final max = position?.maxScrollExtent ?? 0;
                    final width = constraints.maxWidth;
                    final thumb = boardWidth <= width
                        ? width
                        : (width * width / boardWidth).clamp(
                            width < 24 ? width : 24.0,
                            width,
                          );
                    final fraction = max == 0
                        ? 0.0
                        : (position!.pixels / max).clamp(0.0, 1.0);
                    void seek(double x) {
                      if (max == 0 || width == thumb) return;
                      final leading = ar ? width - x : x;
                      _scroll.jumpTo(
                        ((leading - thumb / 2) / (width - thumb)).clamp(
                              0.0,
                              1.0,
                            ) *
                            max,
                      );
                    }

                    return GestureDetector(
                      onTapDown: (e) => seek(e.localPosition.dx),
                      onHorizontalDragUpdate: (e) => seek(e.localPosition.dx),
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xff050506),
                          border: Border.all(color: DesktopTokens.hairline),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Stack(
                          children: [
                            PositionedDirectional(
                              start: (width - thumb) * fraction,
                              top: 0,
                              bottom: 0,
                              width: (thumb - 2).clamp(0.0, width),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: DesktopTokens.accent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 10),
            if (stages.isEmpty && orphans.isEmpty && published.isEmpty)
              Expanded(
                child: Center(
                  child: data?.viewState == BoardViewState.offline
                      // The board is the one screen built to draw with no
                      // line, so it says what it is showing: the copy saved on
                      // this machine.
                      ? OfflineNotice(
                          arabic: ar,
                          body: OfflineCopy.carried(ar),
                          footnote: widget.app.lastSync == null
                              ? null
                              : OfflineCopy.freshness(
                                  widget.app.lastSync!,
                                  ar,
                                ),
                          margin: const EdgeInsets.all(20),
                        )
                      : Text(
                          _emptyMessage,
                          style: const TextStyle(color: ErpTheme.dim),
                        ),
                ),
              )
            else
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final boardHeight = _columnHeight.clamp(
                      0.0,
                      constraints.maxHeight,
                    );
                    return Stack(
                      children: [
                        Align(
                          alignment: AlignmentDirectional.topStart,
                          child: SizedBox(
                            height: boardHeight,
                            child: ListView(
                              controller: _scroll,
                              scrollDirection: Axis.horizontal,
                              children: [
                                SizedBox(
                                  // The web's strip is 44 wide with a 12 px
                                  // gutter beside it; neither may eat the other.
                                  width: _monthWidth + _gap,
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      end: _gap,
                                    ),
                                    child: _MonthsStrip(
                                      text: monthStrip,
                                      onTap: () =>
                                          setState(() => _monthsOpen = true),
                                    ),
                                  ),
                                ),
                                for (final stage in stages)
                                  _column(stage, byStage[stage.id] ?? const []),
                                if (orphans.isNotEmpty) _column(null, orphans),
                                if (showPublished)
                                  _column(null, published, published: true),
                              ],
                            ),
                          ),
                        ),
                        // The web's months tree is an overlay on the board, not
                        // a child of the row: opening it must not reflow or
                        // narrow a single column.
                        if (_monthsOpen)
                          PositionedDirectional(
                            start: 0,
                            top: 0,
                            height: boardHeight,
                            width: (constraints.maxWidth * 0.92).clamp(
                              0.0,
                              420.0,
                            ),
                            child: _MonthsPanel(
                              ar: ar,
                              months: months,
                              activeMonthId: data?.activeMonth?.id,
                              year: _monthPeriod(
                                data?.activeMonth,
                                months,
                              ).year,
                              postCount: data?.cards.length,
                              projectName: data?.activeProject?.name,
                              postRows: [
                                for (final post
                                    in data?.cards ?? const <BoardPost>[])
                                  if (post.status != 'Cancelled' &&
                                      post.status != 'Purged')
                                    _planPost(
                                      post,
                                      data?.stages ?? const <BoardStage>[],
                                      ar,
                                    ),
                              ],
                              canCreatePlan: data?.canCreatePlan == true,
                              onCreatePlan: (year, month) =>
                                  _createPlan(year, month),
                              onClose: () =>
                                  setState(() => _monthsOpen = false),
                              onSelect: (monthId) {
                                data?.selectMonth(monthId);
                                setState(() => _monthsOpen = false);
                              },
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The wide card's save: the post's own fields, nothing else.
  Future<void> _save(BoardPost post, BoardPostDraft draft) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canSavePost(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      await gateway.savePost(post.postId, draft);
      if (_stillHere(post.postId, scope, gateway)) _tell(_saved);
    } finally {
      _busy.remove(post.postId);
    }
  }

  String get _saved => ar ? 'اتحفظ.' : 'Saved.';

  /// "البوست خلص": the writing is done, so the card is saved and its content
  /// stage handed in.
  Future<void> _finishPost(BoardPost post) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canFinishPost(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      await gateway.finishPost(post.postId, _draftFor(post));
      if (_stillHere(post.postId, scope, gateway)) _tell(_stageHandedIn);
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  /// "المرحلة خلصت": the stage the card stands on is handed in.
  Future<void> _finishStage(BoardPost post) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canFinishStage(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      await gateway.finishStage(post.postId);
      if (_stillHere(post.postId, scope, gateway)) _tell(_stageHandedIn);
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  String get _stageHandedIn => ar ? 'اتسلّمت المرحلة.' : 'The stage is in.';

  /// "ابعت للمراجعة": a finished media stage goes to management without
  /// passing through design.
  Future<void> _sendToReview(BoardPost post) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canSendToReview(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      await gateway.sendToReview(post.postId);
      if (_stillHere(post.postId, scope, gateway)) {
        _tell(ar ? 'راح للمراجعة مع الإدارة.' : 'Moved to Review, with management.');
      }
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  /// "رجّع للتنفيذ": one step back, never a jump to the beginning.
  Future<void> _returnToWork(BoardPost post) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canReturnToWork(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      await gateway.returnToWork(post.postId);
      if (_stillHere(post.postId, scope, gateway)) {
        _tell(ar ? 'رجع للتنفيذ.' : 'Returned to work.');
      }
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  /// "حذف": removed for good. The web asks first, in these words.
  Future<void> _deletePost(BoardPost post) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canDeletePost(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ar ? BoardAr.deleteConfirm : BoardEn.deleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ar ? BoardAr.no : BoardEn.no),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ar ? BoardAr.yes : BoardEn.yes),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      _busy.remove(post.postId);
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      await gateway.deletePost(post.postId);
      if (_stillHere(post.postId, scope, gateway)) {
        _tell(ar ? 'اتشال.' : 'Removed.');
      }
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  /// The stage panel's "ضيف رابط": the link joins the post's own links, which
  /// is where the web keeps them.
  Future<void> _addLink(BoardPost post, String link) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canAddLink(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      final draft = _draftFor(post);
      await gateway.savePost(
        post.postId,
        BoardPostDraft(
          title: draft.title,
          content: draft.content,
          plannedDate: draft.plannedDate,
          brief: draft.brief,
          links: [...draft.links, link],
        ),
      );
      if (_stillHere(post.postId, scope, gateway)) _tell(_saved);
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  /// The stage panel's "أرفق ملف": the files go to the stage the card stands
  /// on, as they do on the web. The gateway owns the upload and says whether
  /// it has one; a gateway with no route draws no control.
  Future<void> _attachFile(BoardPost post, BoardPostStage row) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canAttachFile(post.postId) ||
        !_busy.add(post.postId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      await gateway.attachFile(post.postId, row);
      if (_stillHere(post.postId, scope, gateway)) {
        _tell(ar ? 'تم رفع الملف.' : 'File uploaded.');
      }
    } catch (e) {
      if (_stillHere(post.postId, scope, gateway)) _tell(_reason(e));
    } finally {
      _busy.remove(post.postId);
    }
  }

  /// The post as the card holds it, for a verb that saves as it acts.
  BoardPostDraft _draftFor(BoardPost post) => BoardPostDraft(
    title: post.title,
    content: post.content ?? '',
    plannedDate: post.plannedDate,
    brief: post.live?.brief ?? '',
    links: post.live?.links ?? const [],
  );

  Future<void> _createPlan(int year, int month) async {
    final gateway = data;
    if (gateway == null || !gateway.canCreatePlan) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ar ? 'شهر جديد' : 'New month'),
        content: Text(
          ar
              ? 'هيتم إنشاء خطة ${arMonths[month - 1]} $year للمشروع ده.'
              : 'A $year-${month.toString().padLeft(2, '0')} plan will be created for this project.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ar ? 'اعمل الشهر' : 'Create the month'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !identical(data, gateway)) return;
    try {
      await gateway.createPlan(year, month);
    } catch (_) {
      if (mounted) _tell(_failed);
    }
  }

  /// One post in the plan: its title, the stage it stands on, and its circles.
  ///
  /// Kept from the subtasks worker's panel (area 4): the plan is where a post's
  /// journey is read, and the circles are the same widget the phone draws.
  Widget _planPost(BoardPost post, List<BoardStage> stages, bool ar) {
    final index = post.status == 'Completed' || post.status == 'Published'
        ? stages.length
        : stages.indexWhere(
            (stage) => stage.stageInstanceIds.contains(post.columnStageId),
          );
    final atStage = index < 0 || stages.isEmpty
        ? null
        : index >= stages.length
        ? (ar ? 'اتنشر' : 'Published')
        : stages[index].label;
    return Container(
      key: ValueKey('board-plan-post-${post.postId}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: DesktopTokens.raised.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DesktopTokens.cardEdge.withValues(alpha: .8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  post.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: DesktopTokens.ink,
                  ),
                ),
              ),
              if (atStage != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: DesktopTokens.accent.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    index >= stages.length && stages.isNotEmpty
                        ? atStage
                        : '${ar ? 'في' : 'At'} $atStage',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: DesktopTokens.accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          BoardPipelineRow(
            stages: [for (final stage in stages) stage.label],
            currentIndex: index,
            ar: ar,
            postId: post.postId,
          ),
        ],
      ),
    );
  }

  Widget _column(
    BoardStage? stage,
    List<BoardPost> tasks, {
    bool published = false,
  }) {
    final content = stage?.isContent ?? false;
    final column = Container(
      key: ValueKey('board-column-${published ? 'published' : stage?.id}'),
      width: _columnWidth,
      margin: const EdgeInsetsDirectional.only(end: _gap),
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DesktopTokens.hairline),
      ),
      child: Padding(
        // Measured on the live board: 12 on the inline start and 32 on the
        // inline end, so the cards sit close to the edge they are read from
        // (the desktop had 20/40 across). The web's computed bottom padding
        // is 32, but this column is a fixed 336 tall with the cards scrolling
        // inside it, and 32 there pushed the card's own buttons out of reach
        // (board_parity_test's assign flow could not find them). The foot
        // stays at 12, the value the desktop already had.
        padding: const EdgeInsetsDirectional.fromSTEB(12, 32, 32, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 34,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      published
                          ? (ar ? 'تم النشر' : 'Published')
                          : (stage?.label ?? (ar ? Ar.noStage : 'No stage')),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${tasks.length}',
                    style: const TextStyle(color: DesktopTokens.meta, fontSize: 14),
                  ),
                  if (content) ...[
                    const SizedBox(width: 6),
                    BoardPill(
                      key: const ValueKey('board-content-add'),
                      text: '+',
                      squared: true,
                      highlight: true,
                      onTap: role.canCreateContent &&
                              data?.canCreate(stage!.id) == true
                          ? () => _create(stage!)
                          : null,
                    ),
                  ],
                ],
              ),
            ),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  ar ? 'مفيش كروت هنا' : 'No cards here',
                  style: const TextStyle(fontSize: 14, color: DesktopTokens.meta),
                ),
              )
            else
              Expanded(
                child: Stack(
                  children: [
                    ListView.builder(
                      padding: const EdgeInsets.only(bottom: 14),
                      itemCount: tasks.length,
                      itemBuilder: (_, index) {
                        final task = tasks[index];
                        final canMove = role.canMove &&
                            (data?.canMove(task.postId) ?? false);
                        final gateway = data;
                        final canSave = gateway?.canSavePost(task.postId) ?? false;
                        final canFinishPost =
                            gateway?.canFinishPost(task.postId) ?? false;
                        final canFinishStage =
                            gateway?.canFinishStage(task.postId) ?? false;
                        final canSendReview =
                            gateway?.canSendToReview(task.postId) ?? false;
                        // Return to work and Delete are management's, as they
                        // are on the web: an account manager moves and assigns
                        // her own cards and does not send one back or destroy
                        // it (Hisham, 2026-12-19).
                        final canReturn =
                            role.canReturnOrDelete &&
                            (gateway?.canReturnToWork(task.postId) ?? false);
                        final canDelete =
                            role.canReturnOrDelete &&
                            (gateway?.canDeletePost(task.postId) ?? false);
                        final canLink = gateway?.canAddLink(task.postId) ?? false;
                        final card = ProductionBoardCard(
                          key: ValueKey('board-card-${task.postId}'),
                          task: task,
                          details: data?.details(task.postId),
                          projectLabel: data?.activeProject?.name,
                          ar: ar,
                          isContent: content,
                          stages: data?.stagesOf(task.postId) ?? const [],
                          files: task.live?.files ?? const [],
                          fileAccess: PostFileAccess(
                            url: app.fileUrl,
                            headers: app.fileHeaders,
                            save: app.downloadFile,
                          ),
                          queued: data?.hasQueuedWrite(task.postId) ?? false,
                          onOpen: () => _open(task),
                          onAssign: role.canAssign &&
                                  data?.canAssign(task.postId) == true
                              ? () => _assign(task)
                              : null,
                          onMove: canMove ? () => _move(task) : null,
                          columnLabel: published
                              ? (ar ? 'تم النشر' : 'Published')
                              : stage?.label,
                          onSave: canSave
                              ? () => _save(task, _draftFor(task))
                              : null,
                          onFinishPost: canFinishPost
                              ? () => _finishPost(task)
                              : null,
                          onFinishStage: canFinishStage
                              ? () => _finishStage(task)
                              : null,
                          onSendToReview: canSendReview
                              ? () => _sendToReview(task)
                              : null,
                          onReturnToWork: canReturn
                              ? () => _returnToWork(task)
                              : null,
                          onDelete: canDelete ? () => _deletePost(task) : null,
                          deleteReason: canDelete || app.online
                              ? null
                              : (ar
                                  ? 'الحذف محتاج نت: مش ممكن يتنفّذ بعدين، فمش بنعمله في الطابور.'
                                  : 'Delete needs the network: it cannot be replayed later, so it is never queued.'),
                          onAddLink: canLink
                              ? (row, link) => _addLink(task, link)
                              : null,
                          onAttachFile:
                              (gateway?.canAttachFile(task.postId) ?? false)
                              ? (row) => _attachFile(task, row)
                              : null,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _dragDestination(task) != null
                              ? Draggable<BoardPost>(
                                  data: task,
                                  affinity: Axis.horizontal,
                                  maxSimultaneousDrags: 1,
                                  feedback: Material(
                                    type: MaterialType.transparency,
                                    child: Container(
                                      width: _columnWidth - 62,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: DesktopTokens.raised,
                                        border: Border.all(
                                          color: DesktopTokens.accent,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        task.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: .35,
                                    child: card,
                                  ),
                                  child: card,
                                )
                              : card,
                        );
                      },
                    ),
                    // A column that holds more cards than it can show ends on
                    // a scroll edge rather than a card cut through its last
                    // line: the fade is the column's own colour.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 18,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                DesktopTokens.column.withValues(alpha: 0),
                                DesktopTokens.column,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    // The gateway, not a label or a stage position, owns eligible targets.
    if (!kBoardDragEnabled || data == null || (!published && stage == null)) {
      return column;
    }
    final BoardDropTarget target = published
        ? (kind: BoardDropKind.publish, stageId: null)
        : (kind: BoardDropKind.stage, stageId: stage!.id);
    return DragTarget<BoardPost>(
      onWillAcceptWithDetails: (drag) => _acceptsDrop(drag.data, target),
      onAcceptWithDetails: (drag) => _drop(drag.data, target),
      builder: (context, candidates, _) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          border: candidates.isEmpty
              ? null
              : Border.all(color: DesktopTokens.accent),
        ),
        child: column,
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      border: Border.all(color: color.withValues(alpha: 0.5)),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(text, style: TextStyle(color: color, fontSize: 11.5)),
  );
}

/// The months strip the web shows while the tree is closed: one narrow card
/// with the current month written up its length.
class _MonthsStrip extends StatelessWidget {
  const _MonthsStrip({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: DesktopTokens.raised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: DesktopTokens.cardEdge),
      ),
      child: InkWell(
        key: const ValueKey('board-months-strip'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: RotatedBox(
              quarterTurns: ar ? 1 : 3,
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: DesktopTokens.meta,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Year → twelve months → the month's plan, laid out as the web lays it out.
/// Months that have no plan stay visible and grey; a month with a plan is
/// selectable and the active one is filled with the board's gold.
class _MonthsPanel extends StatelessWidget {
  const _MonthsPanel({
    required this.ar,
    required this.months,
    required this.activeMonthId,
    required this.year,
    required this.postCount,
    required this.projectName,
    this.postRows = const [],
    required this.canCreatePlan,
    required this.onCreatePlan,
    required this.onClose,
    required this.onSelect,
  });
  final bool ar;
  final List<BoardMonth> months;
  final String? activeMonthId;
  final int year;
  final int? postCount;
  final String? projectName;

  /// The selected month's posts, each with its stage circles (area 4). Drawn
  /// under the plan's own heading, inside the same gold frame.
  final List<Widget> postRows;
  final bool canCreatePlan;
  final void Function(int year, int month) onCreatePlan;
  final VoidCallback onClose;
  final void Function(String monthId) onSelect;

  @override
  Widget build(BuildContext context) {
    final active = months.where((m) => m.id == activeMonthId).firstOrNull;
    final years = <int>{
      for (final month in months) _monthPeriod(month, months).year,
    }.toList()..sort((a, b) => b.compareTo(a));
    if (years.isEmpty) years.add(year);
    return Container(
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DesktopTokens.hairline),
        // The web's months panel floats over the board (.ws-months-panel),
        // so it takes the overlay lift rather than sitting flat.
        boxShadow: const [DesktopTokens.overlayLift],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 18,
                      end: 18,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  active?.label ?? (ar ? 'الشهور' : 'Months'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: DesktopTokens.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Tooltip(
                                message: ar ? 'اقفل الشهور' : 'Close months',
                                child: Material(
                                color: const Color(0xff2a2b30),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: const BorderSide(
                                    color: DesktopTokens.hairline,
                                  ),
                                ),
                                child: InkWell(
                                  key: const ValueKey('board-months-close'),
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: onClose,
                                  child: SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: Center(
                                      child: Text(
                                        ar ? '‹' : '›',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: DesktopTokens.ink,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (canCreatePlan)
                          Material(
                            color: DesktopTokens.accent,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              key: const ValueKey('board-create-plan'),
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => onCreatePlan(
                                years.isEmpty ? year : years.first,
                                _nextMonthToPlan(
                                  years.isEmpty ? year : years.first,
                                ),
                              ),
                              child: Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  ar
                                      ? '+ إنشاء خطة شهرية'
                                      : '+ New monthly plan',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xff14110a),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 11),
                  if (months.isNotEmpty)
                    for (final shownYear in years) ...[
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 18,
                          end: 18,
                          bottom: 4,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            '$shownYear',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: DesktopTokens.accent,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 6,
                          children: [
                            for (var index = 1; index <= 12; index++)
                              _monthCell(context, shownYear, index),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  if (active != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Container(
                        key: const ValueKey('board-plan-card'),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: DesktopTokens.accent),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${ar ? 'خطة' : 'Plan'} ${active.label}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: DesktopTokens.accent,
                                    ),
                                  ),
                                ),
                                if (postCount != null)
                                  Text(
                                    '$postCount ${ar ? 'بوست' : 'posts'}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: DesktopTokens.meta,
                                    ),
                                  ),
                              ],
                            ),
                            if (projectName != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  projectName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: DesktopTokens.ink,
                                  ),
                                ),
                              ),
                            if (postRows.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ...postRows,
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // A tree taller than the panel ends on a scroll edge rather than a
            // year row chopped by the border.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 22,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        DesktopTokens.column.withValues(alpha: 0),
                        DesktopTokens.column,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _nextMonthToPlan(int shownYear) {
    final planned = <int>{
      for (final month in months)
        if (_monthPeriod(month, months).year == shownYear)
          _monthPeriod(month, months).month,
    };
    final now = DateTime.now();
    if (shownYear == now.year && !planned.contains(now.month)) return now.month;
    for (var index = 1; index <= 12; index++) {
      if (!planned.contains(index)) return index;
    }
    return 12;
  }

  Widget _monthCell(BuildContext context, int shownYear, int index) {
    final match = months.where((month) {
      final period = _monthPeriod(month, months);
      return period.year == shownYear && period.month == index;
    }).firstOrNull;
    final isActive = match != null && match.id == activeMonthId;
    final count = isActive ? postCount : match?.postCount;
    final stacked = isActive && count != null;
    return SizedBox(
      width: 124,
      height: stacked ? 44 : 34,
      child: Material(
        color: isActive ? DesktopTokens.accent : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isActive ? DesktopTokens.accent : DesktopTokens.cardEdge,
          ),
        ),
        child: InkWell(
          key: ValueKey('board-month-$shownYear-$index'),
          borderRadius: BorderRadius.circular(10),
          onTap: match == null ? null : () => onSelect(match.id),
          child: Center(
            child: stacked
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        arMonths[index - 1],
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xff14110a),
                        ),
                      ),
                      Text(
                        '$count ${ar ? 'بوست' : 'posts'}',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xff14110a),
                        ),
                      ),
                    ],
                  )
                : Text(
                    arMonths[index - 1],
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: match == null ? DesktopTokens.meta : DesktopTokens.ink,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

const arMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// A plan's year and month. The gateway supplies them when it knows them; a
/// label such as "ديسمبر 2026" is enough for the tree, and a month without
/// either falls back to the month the board is showing.
({int year, int month}) _monthPeriod(BoardMonth? month, List<BoardMonth> all) {
  final fallback = DateTime.now();
  if (month == null) return (year: fallback.year, month: fallback.month);
  if (month.year != null && month.month != null) {
    return (year: month.year!, month: month.month!);
  }
  final digits = RegExp(r'(\d{4})').firstMatch(month.label);
  var resolvedMonth = fallback.month;
  for (var index = 0; index < arMonths.length; index++) {
    if (month.label.contains(arMonths[index])) resolvedMonth = index + 1;
  }
  return (
    year: digits == null ? fallback.year : int.parse(digits.group(1)!),
    month: resolvedMonth,
  );
}
