import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/status_banner.dart';
import '../widgets/leave_request.dart';
import 'board_card.dart';
import 'board_data.dart';
import 'task_card.dart';

const Set<String> boardHiddenStatuses = {'cancelled', 'canceled', 'completed'};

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

  bool _visible(TaskRow task) =>
      !task.hidden &&
      !boardHiddenStatuses.contains(task.status?.trim().toLowerCase());
  bool _stillHere(int id, (int?, String?) scope, BoardData? gateway) =>
      mounted &&
      identical(data, gateway) &&
      (data?.activeProject?.id, data?.activeMonth?.id) == scope &&
      (data?.cards ?? app.tasks).any(
        (task) => task.taskId == id && _visible(task),
      );

  String get _failed => ar
      ? 'ما تمّش الحفظ. جرّب تاني بعد ما تتأكد من الاتصال.'
      : 'Could not save. Check the connection and try again.';

  void _tell(String words) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(words)));
  }

  Future<T?> _choose<T>(
    String title,
    List<T> options,
    String Function(T) label,
  ) {
    if (options.isEmpty) {
      _tell(ar ? 'مفيش اختيارات متاحة.' : 'No options available.');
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

  Future<void> _assign(TaskRow task) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canAssign(task.taskId) ||
        !_busy.add(task.taskId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      final stages = await gateway.assignmentStages(task.taskId);
      if (!_stillHere(task.taskId, scope, gateway)) return;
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
      );
      if (stage == null || !_stillHere(task.taskId, scope, gateway)) return;
      final people = await gateway.departmentPeople(task.taskId, stage.id);
      if (!_stillHere(task.taskId, scope, gateway)) return;
      final person = await _choose(
        ar
            ? '${stage.label}: مين هيشتغلها؟'
            : '${stage.label}: who will work on it?',
        people,
        (person) => person.name,
      );
      if (person == null ||
          !_stillHere(task.taskId, scope, gateway) ||
          !gateway.canAssign(task.taskId)) {
        return;
      }
      final confirmed = await gateway.assign(task.taskId, stage.id, person.id);
      if (!_stillHere(task.taskId, scope, gateway)) return;
      _tell(
        ar
            ? 'تم الإسناد لقسم ${confirmed.stageLabel ?? stage.label} للموظف ${confirmed.name}. الكارت فضل مكانه.'
            : 'Assigned to ${confirmed.name} in ${confirmed.stageLabel ?? stage.label}. The card stayed in place.',
      );
    } catch (_) {
      if (_stillHere(task.taskId, scope, gateway)) _tell(_failed);
    } finally {
      _busy.remove(task.taskId);
    }
  }

  /// The step a drag may move a card to, from the step it sits in now.
  ///
  /// Forward only, and only from review to publishing: a card in the review
  /// row may be dragged on to the publishing row, and a card anywhere else does
  /// not lift. The publishing row answers null - a card there is waiting to be
  /// published, not to be sent back - so there is no reverse drag to wire up by
  /// accident. Every other move is the card's own Move action, which asks the
  /// server which destinations exist.
  ///
  /// **Do not rebuild a reverse edge from the server's own comment.** The
  /// handler (`move_post` in app/api/routes/production_board.py) says the last
  /// two columns are a free run in both directions, and the code it runs does
  /// not: `free_lane` refuses when the card stands in the final row, and with
  /// five template rows جاهز للنشر is the final row. A card there answers 422
  /// "A card only moves forward. Use Return to work to send it back." The test
  /// beside this file is the authority on the direction, not the comment.
  BoardPublishStep? _dragSuccessor(BoardPublishStep? from) => switch (from) {
    BoardPublishStep.review => BoardPublishStep.readyToPublish,
    _ => null,
  };

  int? _dragDestination(TaskRow task) {
    final gateway = data;
    if (!kBoardDragEnabled) return null;
    if (gateway == null ||
        !_visible(task) ||
        !gateway.canMove(task.taskId) ||
        _busy.contains(task.taskId))
      return null;
    return _dragDestinationWhileMoving(task, gateway);
  }

  int? _dragDestinationWhileMoving(TaskRow task, BoardData gateway) {
    final current = gateway.cards
        .where((row) => row.taskId == task.taskId && _visible(row))
        .firstOrNull;
    if (current == null || current.stageId != task.stageId) return null;
    final stages = gateway.stages;
    final from = stages
        .where((stage) => stage.id == current.stageId)
        .firstOrNull;
    final step = _dragSuccessor(from?.publishStep);
    if (step == null) return null;
    final destinations = stages
        .where((stage) => stage.publishStep == step)
        .toList();
    // No inferred destination if a workflow is incomplete or ambiguous.
    return destinations.length == 1 ? destinations.single.id : null;
  }

  /// Moves a card, either from the card's own Move action (which asks the
  /// server which destinations exist, so the list is the server's answer and
  /// not the client's guess) or from a drop, which can only happen when drag is
  /// on. Offline the gateway refuses, and that refusal is the backstop.
  Future<void> _move(TaskRow task, [int? droppedStage]) async {
    final gateway = data;
    if (gateway == null ||
        !gateway.canMove(task.taskId) ||
        (droppedStage != null && _dragDestination(task) != droppedStage) ||
        !_busy.add(task.taskId)) {
      return;
    }
    final scope = (gateway.activeProject?.id, gateway.activeMonth?.id);
    try {
      final choices = (await gateway.moveStages(
        task.taskId,
      )).where((s) => s.id != task.stageId).toList();
      if (!_stillHere(task.taskId, scope, gateway)) return;
      final stage = await _choose(
        ar ? 'نقل إلى مرحلة' : 'Move to stage',
        droppedStage == null
            ? choices
            : choices.where((s) => s.id == droppedStage).toList(),
        (s) => s.label,
      );
      if (stage == null ||
          !_stillHere(task.taskId, scope, gateway) ||
          !gateway.canMove(task.taskId) ||
          (droppedStage != null &&
              _dragDestinationWhileMoving(task, gateway) != droppedStage)) {
        return;
      }
      await gateway.move(task.taskId, stage.id);
    } catch (_) {
      if (_stillHere(task.taskId, scope, gateway)) _tell(_failed);
    } finally {
      _busy.remove(task.taskId);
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

  void _open(TaskRow task) {
    final scope = (data?.activeProject?.id, data?.activeMonth?.id);
    if (!_stillHere(task.taskId, scope, data) ||
        app.tasks.every((row) => row.taskId != task.taskId || !_visible(row))) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskCardScreen(app: app, task: task),
      ),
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

  List<BoardStage> _cachedStages() => [
    for (final stage in app.stages)
      BoardStage(
        id: stage.stageId,
        label: stage.name,
        isContent: const {
          'content',
          'كونتنت',
        }.contains(stage.name.trim().toLowerCase()),
      ),
  ];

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
      body: _boardBody(),
    ),
  );

  Widget _boardBody() {
    final stages = data?.stages ?? _cachedStages();
    final known = {for (final stage in stages) stage.id};
    final byStage = <int?, List<TaskRow>>{};
    for (final task in data?.cards ?? app.tasks) {
      if (_visible(task)) {
        byStage
            .putIfAbsent(
              known.contains(task.stageId) ? task.stageId : null,
              () => [],
            )
            .add(task);
      }
    }
    final orphans = byStage[null] ?? const [];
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
                ],
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final count = stages.length + (orphans.isEmpty ? 0 : 1);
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
            if (stages.isEmpty && orphans.isEmpty)
              const Expanded(
                child: Center(
                  child: Text(
                    Ar.nothingOnBoard,
                    style: TextStyle(color: ErpTheme.dim),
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

  Widget _column(BoardStage? stage, List<TaskRow> tasks) {
    final content = stage?.isContent ?? false;
    final column = Container(
      key: ValueKey('board-column-${stage?.id}'),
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
                      stage?.label ?? (ar ? Ar.noStage : 'No stage'),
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
                    final canMove = data?.canMove(task.taskId) ?? false;
                    final card = ProductionBoardCard(
                      key: ValueKey('board-card-${task.taskId}'),
                      task: task,
                      details: data?.details(task.taskId),
                      projectLabel: data?.activeProject?.name,
                      ar: ar,
                      isContent: content,
                      onOpen: () => _open(task),
                      onAssign: data?.canAssign(task.taskId) == true
                          ? () => _assign(task)
                          : null,
                      onMove: canMove ? () => _move(task) : null,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _dragDestination(task) != null
                          ? Draggable<TaskRow>(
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
                                    task.title ?? '',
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
    // The two ends of the free run accept a drop, in either direction: the
    // server allows review -> publishing and publishing -> review, and nothing
    // else lifts in the first place. A work column is never a destination, so
    // it is not a target and shows no highlight.
    if (data == null ||
        stage == null ||
        (stage.publishStep != BoardPublishStep.review &&
            stage.publishStep != BoardPublishStep.readyToPublish))
      return column;
    return DragTarget<TaskRow>(
      onWillAcceptWithDetails: (drag) =>
          _dragDestination(drag.data) == stage.id,
      onAcceptWithDetails: (drag) => _move(drag.data, stage.id),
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
