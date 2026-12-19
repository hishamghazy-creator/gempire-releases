import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../board_posts.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/status_banner.dart';
import '../widgets/leave_request.dart';
import 'board_card.dart';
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
  final _scroll = ScrollController();
  final _busy = <int>{};
  bool _monthsOpen = false;
  int? _activeStage;
  AppState get app => widget.app;
  BoardData? get data => widget.data;
  bool get ar => Directionality.of(context) == TextDirection.rtl;
  String get _boardTitle => ar ? 'خط السير' : 'Pipeline';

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
      ? 'ما تمّش الحفظ. جرّب تاني بعد ما تتأكد من الاتصال.'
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
      _tell(whenEmpty ?? (ar ? 'مفيش اختيارات متاحة.' : 'No options available.'));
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

  Future<void> _drop(BoardPost post, BoardDropTarget target) async {
    final gateway = data;
    if (gateway == null ||
        _dragDestination(post) != target ||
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
            : (ar ? 'نقل إلى مرحلة' : 'Move to stage'),
        [label],
        (choice) => choice,
      );
      if (confirmed == null ||
          !_stillHere(post.postId, scope, gateway) ||
          gateway.dragTarget(post) != target) {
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
        ar ? 'نقل إلى مرحلة' : 'Move to stage',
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
    if (!stage.isContent || gateway == null || !gateway.canCreate(stage.id)) {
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
          decoration: InputDecoration(labelText: ar ? 'العنوان' : 'Title'),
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
            child: Text(ar ? 'إضافة' : 'Add'),
          ),
        ],
      ),
    );
    if (value == null ||
        !mounted ||
        !identical(data, gateway) ||
        scope != (gateway.activeProject?.id, gateway.activeMonth?.id) ||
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
    if (current == null) return _boardBody();
    final live = current.live;
    // Keep private post details inside the account-bound board. A global
    // Navigator dialog can survive replacing the workspace with the PIN gate.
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
        AlertDialog(
          key: const ValueKey('board-post-detail'),
          title: Text(current.title),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (current.content?.isNotEmpty == true)
                    SelectableText(current.content!),
                  if (live != null) ...[
                    if (live.files.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(ar ? 'المرفقات' : 'Attachments'),
                      for (final file in live.files) Text(file.filename),
                    ],
                    if (live.cancelledAt != null)
                      Text(
                        '${ar ? 'اتلغى في' : 'Cancelled at'}: ${live.cancelledAt}',
                      ),
                    if (live.cancelledBy != null)
                      Text(
                        '${ar ? 'معرّف اللي ألغى' : 'Cancelled by ID'}: ${live.cancelledBy}',
                      ),
                    if (live.skippedStageNames.isNotEmpty)
                      Text(
                        '${ar ? 'المراحل اللي اتخطّت' : 'Skipped stages'}: ${live.skippedStageNames.join('، ')}',
                      ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => setState(() => _openedPost = null),
              child: Text(ar ? Ar.close : 'Close'),
            ),
          ],
        ),
      ],
    );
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
                    text: app.online ? Ar.online : Ar.offline,
                    color: app.online ? ErpTheme.green : ErpTheme.red,
                  ),
                  const SizedBox(width: 8),
                  if (app.queued > 0)
                    _Pill(
                      text: '${app.queued} ${Ar.queued}',
                      color: ErpTheme.amber,
                    ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: Ar.requestLeave,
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
                  tooltip: Ar.listView,
                  onPressed: () => app.showList(),
                  icon: const Icon(Icons.view_list_outlined, size: 19),
                ),
                IconButton(
                  tooltip: Ar.syncNow,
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
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'signout', child: Text(Ar.signOut)),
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
          ? 'مالَكش صلاحية تفتح لوحة المشروع ده'
          : 'You cannot open this project board',
    BoardViewState.loading =>
      ar ? 'بنحمّل لوحة الإنتاج' : 'Loading Production Board',
    BoardViewState.offline =>
      ar
          ? 'مفيش اتصال لتحميل لوحة الإنتاج'
          : 'Offline. Production Board could not load.',
    BoardViewState.unavailable ||
    null => ar ? 'لوحة الإنتاج مش متاحة' : 'Production Board unavailable',
    BoardViewState.ready => ar ? Ar.nothingOnBoard : 'No posts on this board',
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
    final expandedMonthWidth = _monthsOpen && months.isNotEmpty
        ? 164.0
        : _monthWidth;
    final monthLabel = data?.activeMonth?.label;
    final monthText = ar ? 'الشهور' : 'Months';
    final monthStrip = monthLabel == null
        ? monthText
        : '$monthText · $monthLabel';

    return DecoratedBox(
      decoration: const BoxDecoration(color: BoardPaint.background),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(40, 56, 40, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _boardTitle,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: BoardPaint.gold,
              ),
            ),
            if (project != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: PopupMenuButton<int>(
                  tooltip: ar ? 'اختار المشروع' : 'Choose project',
                  onSelected: (id) {
                    data?.selectProject(id);
                    setState(() => _activeStage = null);
                    _jump(0);
                  },
                  itemBuilder: (_) => [
                    for (final p in data?.projects ?? const <BoardProject>[])
                      PopupMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          project.name,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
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
            const Divider(height: 1, color: BoardPaint.border),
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
                  BoardPill(
                    text: '$monthText ${_monthsOpen ? '⌄' : '›'}',
                    onTap: months.isEmpty
                        ? null
                        : () => setState(() => _monthsOpen = !_monthsOpen),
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
                    expandedMonthWidth +
                    _monthGap +
                    count * (_columnWidth + _gap);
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
                          border: Border.all(color: BoardPaint.border),
                          borderRadius: BorderRadius.circular(8),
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
                                  color: BoardPaint.gold,
                                  borderRadius: BorderRadius.circular(7),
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
                  child: Text(
                    _emptyMessage,
                    style: const TextStyle(color: ErpTheme.dim),
                  ),
                ),
              )
            else
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => Align(
                    alignment: AlignmentDirectional.topStart,
                    child: SizedBox(
                      height: constraints.maxHeight.clamp(
                        0.0,
                        ar ? 617.0 : 586.0,
                      ),
                      child: ListView(
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        children: [
                          Container(
                            width: expandedMonthWidth,
                            margin: const EdgeInsetsDirectional.only(
                              end: _monthGap,
                            ),
                            decoration: BoxDecoration(
                              color: BoardPaint.card,
                              border: Border.all(color: BoardPaint.cardBorder),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: _monthsOpen && months.isNotEmpty
                                ? ListView(
                                    children: [
                                      ListTile(
                                        title: Text(monthText),
                                        onTap: () =>
                                            setState(() => _monthsOpen = false),
                                      ),
                                      for (final month in months)
                                        ListTile(
                                          dense: true,
                                          selected:
                                              month.id == data?.activeMonth?.id,
                                          title: Text(month.label),
                                          onTap: () {
                                            data?.selectMonth(month.id);
                                            setState(() => _monthsOpen = false);
                                          },
                                        ),
                                    ],
                                  )
                                : InkWell(
                                    onTap: months.isEmpty
                                        ? null
                                        : () => setState(
                                            () => _monthsOpen = true,
                                          ),
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 9),
                                        child: RotatedBox(
                                          quarterTurns: ar ? 1 : 3,
                                          child: Text(
                                            '$monthStrip  ›',
                                            style: const TextStyle(
                                              color: BoardPaint.dim,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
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
                ),
              ),
          ],
        ),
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
        color: BoardPaint.column,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: BoardPaint.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(22, 39, 40, 14),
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
                    style: const TextStyle(color: BoardPaint.dim, fontSize: 14),
                  ),
                  if (content) ...[
                    const SizedBox(width: 6),
                    BoardPill(
                      key: const ValueKey('board-content-add'),
                      text: '+',
                      squared: true,
                      highlight: true,
                      onTap: data?.canCreate(stage!.id) == true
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
                  style: const TextStyle(fontSize: 14, color: BoardPaint.dim),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: tasks.length,
                  itemBuilder: (_, index) {
                    final task = tasks[index];
                    final canMove = data?.canMove(task.postId) ?? false;
                    final card = ProductionBoardCard(
                      key: ValueKey('board-card-${task.postId}'),
                      task: task,
                      details: data?.details(task.postId),
                      projectLabel: data?.activeProject?.name,
                      ar: ar,
                      isContent: content,
                      onOpen: () => _open(task),
                      onAssign: data?.canAssign(task.postId) == true
                          ? () => _assign(task)
                          : null,
                      onMove: canMove ? () => _move(task) : null,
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
                                    color: BoardPaint.card,
                                    border: Border.all(color: BoardPaint.gold),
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
      onWillAcceptWithDetails: (drag) => _dragDestination(drag.data) == target,
      onAcceptWithDetails: (drag) => _drop(drag.data, target),
      builder: (context, candidates, _) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          border: candidates.isEmpty
              ? null
              : Border.all(color: BoardPaint.gold),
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
