import 'dart:io';

import 'package:flutter/material.dart';

import '../board_posts.dart';
import '../design/desktop_tokens.dart';
import '../i18n/loc.dart';

/// What a file tile needs from the signed-in account: where the bytes are, the
/// session that may read them, and a way to hand a file to the operating
/// system. Passed in rather than reached for, so a test can render the card
/// with no account and no network.
class PostFileAccess {
  const PostFileAccess({
    required this.url,
    required this.headers,
    required this.save,
    this.image,
  });

  /// The download address of one stored file.
  final String Function(String fileId) url;

  /// The session the server expects, the same one the pages talk with.
  final Map<String, String> headers;

  /// Copies the file somewhere the operating system can open it. Null when the
  /// download did not land, so the caller can say so instead of opening
  /// nothing.
  final Future<String?> Function(String fileId, String filename) save;

  /// The picture for one file: a network read in the app, and a memory image in
  /// a render test, so the picture in a golden is a picture and not the mark a
  /// blocked request leaves behind.
  final ImageProvider Function(PostFile file)? image;

  ImageProvider imageOf(PostFile f) =>
      image?.call(f) ?? NetworkImage(url(f.fileId), headers: headers);

  /// A client for a card with no session (a test, or a screen opened before
  /// sign-in): the tiles still draw, and nothing is fetched.
  static PostFileAccess none() => PostFileAccess(
        url: (id) => '',
        headers: const {},
        save: (id, name) async => null,
      );
}

/// The files on a card, drawn the way the phone app draws them: a row of
/// rounded tiles - the picture itself, a play mark for a video, a paperclip for
/// anything else - and one gallery behind them holding every file on the card.
///
/// Before this, the desktop showed the names as bare lines of text in the post
/// dialog: a board where a photo of the work could not be seen at all.
class PostFilesStrip extends StatelessWidget {
  const PostFilesStrip({
    super.key,
    required this.files,
    required this.access,
    required this.ar,
    this.title,
  });

  final List<PostFile> files;
  final PostFileAccess access;
  final bool ar;

  /// Shown above the tiles. Empty draws no heading, for a caller that already
  /// has one.
  final String? title;

  static bool isImage(PostFile f) {
    final ct = (f.contentType ?? '').toLowerCase();
    if (ct.startsWith('image/')) return true;
    return _extIn(f.filename, const ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'heic']);
  }

  static bool isVideo(PostFile f) {
    final ct = (f.contentType ?? '').toLowerCase();
    if (ct.startsWith('video/')) return true;
    return _extIn(f.filename, const ['mp4', 'mov', 'm4v', 'webm', 'mkv', 'avi', '3gp']);
  }

  static bool _extIn(String name, List<String> exts) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return false;
    return exts.contains(name.substring(dot + 1).toLowerCase());
  }

  void _open(BuildContext context, int index) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .72),
      builder: (_) => PostFilesGallery(
        files: files,
        start: index,
        access: access,
        ar: ar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Text(
            title!,
            style: const TextStyle(
              color: DesktopTokens.meta,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < files.length; i++) _tile(context, files[i], i),
          ],
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, PostFile f, int index) {
    final image = isImage(f);
    final video = isVideo(f);
    return Tooltip(
      message: f.filename,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: ValueKey('post-file-${f.fileId}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => _open(context, index),
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x1AFFFFFF)),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x0FFFFFFF), Color(0x05FFFFFF)],
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x47000000), blurRadius: 16, offset: Offset(0, 6)),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: image
                ? Image(
                    image: access.imageOf(f),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(Icons.broken_image_outlined, color: DesktopTokens.meta, size: 22),
                    ),
                  )
                : Center(
                    child: Icon(
                      video ? Icons.play_circle_outline : Icons.attach_file,
                      color: video ? DesktopTokens.accent : DesktopTokens.meta,
                      size: video ? 30 : 22,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// One file at a time, and a way to the next: the phone app's gallery, on the
/// desktop. Images zoom, a video hands itself to Windows' own player, a
/// document opens in whatever the office PC has for it.
class PostFilesGallery extends StatefulWidget {
  const PostFilesGallery({
    super.key,
    required this.files,
    required this.access,
    required this.ar,
    this.start = 0,
  });

  final List<PostFile> files;
  final PostFileAccess access;
  final bool ar;
  final int start;

  @override
  State<PostFilesGallery> createState() => _PostFilesGalleryState();
}

class _PostFilesGalleryState extends State<PostFilesGallery> {
  late final PageController _pages = PageController(initialPage: widget.start);
  late int _at = widget.start;
  bool _opening = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _handToSystem(PostFile f) async {
    setState(() => _opening = true);
    final path = await widget.access.save(f.fileId, f.filename);
    if (!mounted) return;
    setState(() => _opening = false);
    if (path == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(widget.ar ? 'الملف ما نزلش. جرّب تاني.' : 'The file did not download. Try again.')),
      );
      return;
    }
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', path], runInShell: false);
      } else if (Platform.isMacOS) {
        await Process.start('open', [path]);
      } else {
        await Process.start('xdg-open', [path]);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(widget.ar ? 'مفيش برنامج بيفتح الملف ده.' : 'No program here opens that file.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.files[_at];
    final many = widget.files.length > 1;
    // The gallery follows the app's own direction: an Arabic card gets an
    // Arabic gallery, whatever direction the route above it happens to carry.
    return Directionality(
      textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Dialog(
      elevation: 0,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        width: 760,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x1AFFFFFF)),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xF0222328), Color(0xF7141518)],
          ),
          // The web's --shadow-lg: the lift a sheet leaves the page with.
          boxShadow: const [DesktopTokens.sheetLift],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    f.filename,
                    key: const ValueKey('post-file-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    // An Arabic file name reads right to left, a Latin one left
                    // to right: the name itself decides, as on the web.
                    textDirection: RegExp(r'[\u0600-\u06ff]').hasMatch(f.filename)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    textAlign: TextAlign.start,
                    style: const TextStyle(
                      color: DesktopTokens.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (many)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '${_at + 1} / ${widget.files.length}',
                      key: const ValueKey('post-file-count'),
                      style: const TextStyle(color: DesktopTokens.meta, fontSize: 12),
                    ),
                  ),
                IconButton(
                  key: const ValueKey('post-file-close'),
                  tooltip: webAr('Close', arabic: widget.ar),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close, size: 18, color: DesktopTokens.ink),
                  style: IconButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99),
                      side: const BorderSide(color: Color(0x1FFFFFFF)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 460,
              child: Row(
                children: [
                  if (many) _nav(previous: true),
                  Expanded(
                    child: PageView.builder(
                      key: const ValueKey('post-file-pages'),
                      controller: _pages,
                      itemCount: widget.files.length,
                      onPageChanged: (i) => setState(() => _at = i),
                      itemBuilder: (_, i) => _page(widget.files[i]),
                    ),
                  ),
                  if (many) _nav(previous: false),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _nav({required bool previous}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SizedBox(
        width: 40,
        height: 64,
        child: OutlinedButton(
          key: ValueKey(previous ? 'post-file-prev' : 'post-file-next'),
          onPressed: () {
            final target = previous ? _at - 1 : _at + 1;
            if (target < 0 || target >= widget.files.length) return;
            _pages.animateToPage(target, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
          },
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            side: const BorderSide(color: Color(0x1AFFFFFF)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(previous ? '‹' : '›', style: const TextStyle(fontSize: 22, color: DesktopTokens.ink)),
        ),
      ),
    );
  }

  Widget _page(PostFile f) {
    if (PostFilesStrip.isImage(f)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: InteractiveViewer(
          maxScale: 5,
          child: Image(
            image: widget.access.imageOf(f),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Center(
              child: Icon(Icons.broken_image_outlined, color: DesktopTokens.meta, size: 42),
            ),
          ),
        ),
      );
    }
    final video = PostFilesStrip.isVideo(f);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            video ? Icons.play_circle_outline : Icons.insert_drive_file_outlined,
            color: video ? DesktopTokens.accent : DesktopTokens.meta,
            size: 56,
          ),
          const SizedBox(height: 10),
          Text(
            f.filename,
            textAlign: TextAlign.center,
            style: const TextStyle(color: DesktopTokens.meta, fontSize: 12),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const ValueKey('post-file-open'),
            onPressed: _opening ? null : () => _handToSystem(f),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(
              _opening
                  ? (widget.ar ? 'بيحضّر الملف…' : 'Preparing the file…')
                  : (widget.ar ? 'افتح الملف' : 'Open the file'),
            ),
          ),
        ],
      ),
    );
  }
}
