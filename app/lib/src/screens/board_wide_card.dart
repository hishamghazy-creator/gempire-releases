/// The wide card: the web's `float-panel`, rebuilt on the desktop.
///
/// On the web the open icon (⤢) opens this panel, and it is where a post is
/// actually written: the task title, the caption with an emoji chip and a
/// character count, the planned date, the brief, a preview of what the
/// publishing station will send, the links and the reference images. The
/// desktop used to answer the same icon with a read-only dialog that showed
/// the content and nothing else, which is the "different, thinner card" the
/// board was judged to be.
///
/// The measurements are the browser's own, read off the live panel at
/// 1.3.148: 880 wide, --surface-raised at 96%, 14px corners, a two-column
/// grid of 548 and 274 with a 10/14 gap, inputs on --surface-sunken inside a
/// #363736 hairline at 10px, the caption box with its own 12px corner and a
/// --surface-overlay foot, the preview on the same sunken surface.
library;

import 'package:flutter/material.dart';

import '../board_posts.dart';
import '../strings.dart';
import '../design/desktop_tokens.dart';
import 'board_data.dart';
import 'board_stage_panel.dart' show BoardActionButton;
import 'post_files.dart';
import '../i18n/loc.dart';

class BoardWideCard extends StatefulWidget {
  const BoardWideCard({
    super.key,
    required this.post,
    required this.ar,
    this.projectLabel,
    this.details,
    this.columnLabel,
    this.files = const [],
    this.fileAccess,
    this.onSave,
    this.onSkip,
  });

  final BoardPost post;
  final bool ar;
  final String? projectLabel;
  final BoardCardDetails? details;
  final String? columnLabel;
  final List<PostFile> files;
  final PostFileAccess? fileAccess;

  /// Save writes the panel's fields. Null means this gateway cannot save a
  /// post yet, and the button says so instead of pretending.
  final Future<void> Function(BoardPostDraft draft)? onSave;
  final VoidCallback? onSkip;

  @override
  State<BoardWideCard> createState() => _BoardWideCardState();
}

class _BoardWideCardState extends State<BoardWideCard> {
  late final TextEditingController _title;
  late final TextEditingController _caption;
  late final TextEditingController _date;
  late final TextEditingController _brief;
  late List<String> _links;
  bool _busy = false;
  String? _error;

  bool get ar => widget.ar;

  @override
  void initState() {
    super.initState();
    final post = widget.post;
    _title = TextEditingController(text: post.title);
    _caption = TextEditingController(text: post.content ?? '');
    _date = TextEditingController(text: post.plannedDate ?? '');
    _brief = TextEditingController(text: post.live?.brief ?? '');
    _links = [...?post.live?.links];
  }

  @override
  void dispose() {
    _title.dispose();
    _caption.dispose();
    _date.dispose();
    _brief.dispose();
    super.dispose();
  }

  /// The facts the card can only know from the live read.
  List<String> get _facts {
    final live = widget.post.live;
    if (live == null) return const [];
    return [
      if (live.cancelledAt != null)
        '${ar ? BoardAr.cancelledAt : BoardEn.cancelledAt}: ${live.cancelledAt}',
      if (live.cancelledBy != null)
        '${ar ? BoardAr.cancelledBy : BoardEn.cancelledBy}: ${live.cancelledBy}',
      if (live.skippedStageNames.isNotEmpty)
        '${ar ? BoardAr.skipped : BoardEn.skipped}: '
            '${live.skippedStageNames.join(ar ? '، ' : ', ')}',
    ];
  }

  BoardPostDraft get _draft => BoardPostDraft(
    title: _title.text.trim(),
    content: _caption.text,
    plannedDate: _date.text.trim().isEmpty ? null : _date.text.trim(),
    brief: _brief.text,
    links: List.unmodifiable(_links),
  );

  Future<void> _save() async {
    final save = widget.onSave;
    if (save == null) {
      _tell(ar ? BoardAr.notAvailable : BoardEn.notAvailable);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await save(_draft);
    } catch (e) {
      if (mounted) {
        setState(() => _error = '$e'.replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _tell(String words) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(words)));
  }

  /// The card names its own font family instead of inheriting one - see the
  /// note on ProductionBoardCard: the card's own styles set no family, and it
  /// is the surface that was photographed with broken Arabic.
  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: TextStyle(
      fontFamily: widget.ar ? DesktopTokens.arabicFamily : DesktopTokens.cardLatinFamily,
      fontFamilyFallback: DesktopTokens.familyFallback,
    ),
    child: _card(context),
  );

  Widget _card(BuildContext context) {
    final project = widget.projectLabel ?? '';
    final details = widget.details;
    final assignment = details?.assignment;
    final status = details?.statusLabel ?? '';
    final statusColor = switch (details?.signal) {
      BoardCardSignal.warning => DesktopTokens.warning,
      BoardCardSignal.finished || BoardCardSignal.approved =>
        DesktopTokens.success,
      BoardCardSignal.active || null => DesktopTokens.info,
    };

    return Container(
      key: const ValueKey('board-post-detail'),
      width: 880,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xff1f2024).withValues(alpha: .97),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DesktopTokens.cardEdge),
        boxShadow: const [
          BoxShadow(color: Color(0x80000000), blurRadius: 26, offset: Offset(0, 10)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(project, status, statusColor, assignment),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _titleField(),
                  _captionField(),
                  _dateField(),
                  _briefField(),
                  _preview(project),
                  _linksBlock(),
                  _referencesBlock(),
                  if (widget.files.isNotEmpty && widget.fileAccess != null) ...[
                    const SizedBox(height: 14),
                    _label(ar ? BoardAr.attachments : BoardEn.attachments),
                    const SizedBox(height: 6),
                    // The names, then the pictures: a tile is a thumbnail and
                    // a person reading the card still needs to know what the
                    // file is called.
                    for (final file in widget.files)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          file.filename,
                          key: ValueKey('board-wide-file-${file.fileId}'),
                          style: TextStyle(
                            fontSize: ar ? 13 : 12,
                            color: DesktopTokens.secondary,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    PostFilesStrip(
                      files: widget.files,
                      access: widget.fileAccess!,
                      ar: ar,
                    ),
                  ],
                  // What the read-only dialog said and the editor must keep
                  // saying: a cancelled post, who cancelled it, and the
                  // stages the workflow skipped.
                  if (_facts.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: DesktopTokens.hairline),
                    const SizedBox(height: 8),
                    for (final line in _facts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          line,
                          style: TextStyle(
                            fontSize: ar ? 13 : 12,
                            color: DesktopTokens.secondary,
                          ),
                        ),
                      ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      key: const ValueKey('board-wide-error'),
                      style: const TextStyle(
                        color: DesktopTokens.lampWork,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Text(
    text,
    style: TextStyle(
      fontSize: ar ? 12.5 : 12,
      height: ar ? 1.5 : 1.35,
      fontWeight: FontWeight.w700,
      color: DesktopTokens.meta,
    ),
  );

  Widget _head(
    String project,
    String status,
    Color statusColor,
    BoardAssignment? assignment,
  ) {
    final who = assignment == null
        ? null
        : '${webAr('Assigned to', arabic: ar)} ${assignment.name}'
              '${assignment.stageLabel == null || assignment.stageLabel!.isEmpty ? '' : ' · ${assignment.stageLabel}'}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (project.isNotEmpty)
                Text(
                  project.toUpperCase(),
                  style: TextStyle(
                    fontSize: ar ? 12 : 11,
                    height: ar ? 1.5 : 1.5,
                    fontWeight: FontWeight.w700,
                    color: DesktopTokens.meta,
                  ),
                ),
              Text(
                widget.post.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: ar ? 18 : 17,
                  height: ar ? 1.4 : 1.3,
                  fontWeight: FontWeight.w800,
                  color: DesktopTokens.ink,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (status.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: statusColor),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: ar ? 13 : 12,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  if (who != null)
                    Text(
                      who,
                      style: TextStyle(
                        fontSize: ar ? 13 : 12,
                        height: ar ? 1.5 : 1.35,
                        fontWeight: FontWeight.w800,
                        color: DesktopTokens.ink,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BoardActionButton(
              buttonKey: const ValueKey('board-wide-save'),
              label: ar ? BoardAr.save : BoardEn.save,
              primary: true,
              compact: false,
              onPressed: _busy ? null : _save,
            ),
            const SizedBox(width: 8),
            BoardActionButton(
              buttonKey: const ValueKey('board-wide-skip'),
              label: ar ? BoardAr.skip : BoardEn.skip,
              compact: false,
              icon: Icons.close,
              onPressed: widget.onSkip,
            ),
          ],
        ),
      ],
    );
  }

  /// One labelled input. The web's `.field`: a 12.5px label 6 above a 43-tall
  /// input on --surface-sunken.
  Widget _field({
    required String label,
    required Widget child,
    double width = double.infinity,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label(label),
          const SizedBox(height: 6),
          child,
        ],
      ),
    ),
  );

  InputDecoration _decoration({String? hint}) => InputDecoration(
    isDense: true,
    hintText: hint,
    hintStyle: TextStyle(
      fontSize: ar ? 13 : 12.5,
      color: DesktopTokens.meta.withValues(alpha: .8),
    ),
    filled: true,
    fillColor: DesktopTokens.sunken,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: DesktopTokens.hairline),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: DesktopTokens.hairline),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: DesktopTokens.accent),
    ),
  );

  Widget _titleField() => _field(
    label: ar ? BoardAr.taskTitle : BoardEn.taskTitle,
    width: 548,
    child: TextField(
      key: const ValueKey('board-wide-title'),
      controller: _title,
      style: TextStyle(fontSize: ar ? 14.5 : 14, color: DesktopTokens.ink),
      decoration: _decoration(),
    ),
  );

  Widget _captionField() {
    final count = _caption.text.runes.length;
    return _field(
      label: ar ? BoardAr.content : BoardEn.content,
      child: Container(
        decoration: BoxDecoration(
          color: DesktopTokens.sunken,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: DesktopTokens.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('board-wide-caption'),
              controller: _caption,
              minLines: 5,
              maxLines: 8,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                fontSize: ar ? 15 : 14,
                height: ar ? 1.7 : 1.6,
                color: DesktopTokens.ink,
              ),
              decoration: _decoration(
                hint: ar ? BoardAr.captionHint : BoardEn.captionHint,
              ).copyWith(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
            // The web's caption foot: the emoji chip and the count, on
            // --surface-overlay.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: const BoxDecoration(
                color: DesktopTokens.overlay,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(11),
                ),
              ),
              child: Row(
                children: [
                  _emojiChip(),
                  const Spacer(),
                  Text(
                    ar ? BoardAr.charCount(count) : BoardEn.charCount(count),
                    key: const ValueKey('board-wide-count'),
                    style: TextStyle(
                      fontSize: ar ? 13 : 12,
                      color: DesktopTokens.meta,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _emojis = [
    '😊', '😂', '🥰', '😍', '🔥', '✨', '💛', '👏', '🙌', '💯',
    '📸', '🎬', '🎯', '📌', '✅', '⭐', '🌙', '☀️', '🎉', '❤️',
  ];

  Widget _emojiChip() => PopupMenuButton<String>(
    key: const ValueKey('board-wide-emoji'),
    tooltip: '',
    color: DesktopTokens.overlay,
    onSelected: (emoji) {
      final selection = _caption.selection;
      final text = _caption.text;
      final at = selection.isValid ? selection.start : text.length;
      _caption.text = text.replaceRange(at, at, emoji);
      _caption.selection = TextSelection.collapsed(offset: at + emoji.length);
      setState(() {});
    },
    itemBuilder: (_) => [
      PopupMenuItem<String>(
        enabled: false,
        child: SizedBox(
          width: 232,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final emoji in _emojis)
                InkWell(
                  onTap: () => Navigator.of(context).pop(emoji),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(emoji, style: const TextStyle(fontSize: 18)),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: DesktopTokens.sunken,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: DesktopTokens.cardEdge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.emoji_emotions_outlined,
            size: 14,
            color: DesktopTokens.secondary,
          ),
          const SizedBox(width: 6),
          Text(
            webAr('Emoji', arabic: ar),
            style: TextStyle(
              fontSize: ar ? 13 : 12,
              fontWeight: FontWeight.w600,
              color: DesktopTokens.secondary,
            ),
          ),
          const Icon(
            Icons.arrow_drop_down,
            size: 16,
            color: DesktopTokens.secondary,
          ),
        ],
      ),
    ),
  );

  Widget _dateField() => _field(
    label: ar ? BoardAr.dateField : BoardEn.dateField,
    width: 548,
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('board-wide-date'),
            controller: _date,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: ar ? 14.5 : 14, color: DesktopTokens.ink),
            decoration: _decoration(
              hint: ar ? BoardAr.dateHint : BoardEn.dateHint,
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          key: const ValueKey('board-wide-date-pick'),
          tooltip: ar ? BoardAr.dateField : BoardEn.dateField,
          onPressed: _pickDate,
          style: IconButton.styleFrom(
            backgroundColor: DesktopTokens.sunken,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: DesktopTokens.hairline),
            ),
            minimumSize: const Size(44, 44),
          ),
          icon: const Icon(
            Icons.calendar_today_outlined,
            size: 16,
            color: DesktopTokens.secondary,
          ),
        ),
      ],
    ),
  );

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final current = DateTime.tryParse(_date.text.trim()) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null) return;
    setState(() {
      _date.text =
          '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
    });
  }

  Widget _briefField() => _field(
    label: ar ? BoardAr.brief : BoardEn.brief,
    child: TextField(
      key: const ValueKey('board-wide-brief'),
      controller: _brief,
      minLines: 2,
      maxLines: 4,
      style: TextStyle(
        fontSize: ar ? 15 : 14,
        height: ar ? 1.7 : 1.6,
        color: DesktopTokens.ink,
      ),
      decoration: _decoration(),
    ),
  );

  /// "كما سيُنشر": the card as the publishing station will send it — the
  /// account's avatar letter, the project, the planned day, and the caption.
  Widget _preview(String project) {
    final initial = project.trim().isEmpty
        ? 'G'
        : project.trim().characters.first.toUpperCase();
    final day = _date.text.trim();
    final when = day.isEmpty
        ? (ar ? BoardAr.noPlannedDate : BoardEn.noPlannedDate)
        : (ar ? arDate(day) : day);
    return _field(
      label: ar ? BoardAr.asPublished : BoardEn.asPublished,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: DesktopTokens.sunken,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: DesktopTokens.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xffd9a928),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xff1b1b1b),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: ar ? 14.5 : 13.5,
                          fontWeight: FontWeight.w700,
                          color: DesktopTokens.ink,
                        ),
                      ),
                      Text(
                        when,
                        key: const ValueKey('board-wide-preview-date'),
                        style: TextStyle(
                          fontSize: ar ? 12.5 : 12,
                          color: DesktopTokens.meta,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _caption.text.trim().isEmpty
                  ? (ar ? BoardAr.noTextYet : BoardEn.noTextYet)
                  : _caption.text,
              key: const ValueKey('board-wide-preview-text'),
              style: TextStyle(
                fontSize: ar ? 14.5 : 14,
                height: ar ? 1.75 : 1.6,
                color: DesktopTokens.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              ar ? BoardAr.previewFoot : BoardEn.previewFoot,
              style: TextStyle(
                fontSize: ar ? 12.5 : 12,
                color: DesktopTokens.meta,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linksBlock() => _field(
    label: ar ? BoardAr.links : BoardEn.links,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_links.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final link in _links)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.link,
                          size: 14,
                          color: DesktopTokens.meta,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: SelectableText(
                            link,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: ar ? 13 : 12.5,
                              color: DesktopTokens.secondary,
                            ),
                          ),
                        ),
                        IconButton(
                          key: ValueKey('board-wide-link-remove-$link'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _links.remove(link)),
                          icon: const Icon(
                            Icons.close,
                            size: 13,
                            color: DesktopTokens.meta,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BoardActionButton(
            buttonKey: const ValueKey('board-wide-add-link'),
            label: ar ? BoardAr.addLink : BoardEn.addLink,
            onPressed: _addLink,
          ),
        ),
      ],
    ),
  );

  Future<void> _addLink() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ar ? BoardAr.addLink : BoardEn.addLink),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: _decoration(hint: 'https://'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(ar ? BoardAr.no : BoardEn.no),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(ar ? BoardAr.add : BoardEn.add),
          ),
        ],
      ),
    );
    if (!mounted || value == null || value.isEmpty) return;
    if (_links.length >= 10) {
      _tell(webAr('Up to 10 links.', arabic: ar));
      return;
    }
    setState(() => _links.add(value));
  }

  Widget _referencesBlock() => _field(
    label: ar ? BoardAr.references : BoardEn.references,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          ar ? BoardAr.referencesNote : BoardEn.referencesNote,
          style: TextStyle(
            fontSize: ar ? 12.5 : 12,
            color: DesktopTokens.meta,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BoardActionButton(
            buttonKey: const ValueKey('board-wide-add-reference'),
            label: ar ? BoardAr.addReference : BoardEn.addReference,
            // The reference images are a per-post read the board payload does
            // not carry (GET /api/production-board/posts/{id}/reference-images)
            // and this build has no upload path, so the control says so.
            onPressed: () => _tell(
              ar ? BoardAr.notAvailable : BoardEn.notAvailable,
            ),
          ),
        ),
      ],
    ),
  );
}
