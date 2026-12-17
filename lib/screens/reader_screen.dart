import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../models/book.dart';
import '../models/note.dart';
import '../models/reader_theme.dart';
import '../services/library.dart';
import '../theme.dart';
import '../widgets/silk_loader.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.book});

  final Book book;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final _controller = PdfViewerController();
  final _lib = Library.instance;
  final _searchController = TextEditingController();

  // Created in onViewerReady, not here. PdfTextSearcher's constructor
  // registers for document changes immediately, and during build the
  // controller has no document yet — which throws and takes the page down.
  PdfTextSearcher? _searcher;

  bool _searching = false;
  Timer? _searchDebounce;

  bool _chromeVisible = true;
  bool _ready = false;
  String? _error;
  int _page = 1;
  int _pageCount = 0;
  List<PdfOutlineNode> _outline = const [];

  /// Writing to SharedPreferences on every page turn is wasteful; settle first.
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _page = widget.book.lastPage;
    _pageCount = widget.book.pageCount;
  }

  void _onSearchUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searcher?.removeListener(_onSearchUpdate);
    _searcher?.dispose();
    _saveTimer?.cancel();
    _flushProgress();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _flushProgress() {
    // Fire and forget — dispose() cannot await.
    unawaited(_lib.updateProgress(widget.book, _page));
  }

  void _onPageChanged(int? pageNumber) {
    if (pageNumber == null) return;
    setState(() => _page = pageNumber);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), _flushProgress);
  }

  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    SystemChrome.setEnabledSystemUIMode(
      _chromeVisible ? SystemUiMode.edgeToEdge : SystemUiMode.immersive,
    );
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final text = raw.trim();
    if (text.length < 2) {
      _searcher?.resetTextSearch();
      setState(() {});
      return;
    }
    // Wait for a pause in typing; each keystroke would otherwise restart a
    // full-document scan.
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _searcher?.startTextSearch(text, caseInsensitive: true);
    });
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _searchDebounce?.cancel();
        _searchController.clear();
        _searcher?.resetTextSearch();
      } else {
        _chromeVisible = true;
      }
    });
  }

  Future<void> _jumpToPage() async {
    final controller = TextEditingController(text: '$_page');
    final target = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: _pageCount > 0 ? '1 – $_pageCount' : 'Page number',
          ),
          onSubmitted: (v) => Navigator.pop(context, int.tryParse(v)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text)),
            child: const Text('Go'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (target == null) return;
    final max = _pageCount > 0 ? _pageCount : target;
    final clamped = target.clamp(1, max);
    await _controller.goToPage(pageNumber: clamped);
  }

  /// Depth-first flatten, carrying nesting depth for indentation.
  void _flatten(
    List<PdfOutlineNode> nodes,
    int depth,
    List<(PdfOutlineNode, int)> out,
  ) {
    for (final node in nodes) {
      out.add((node, depth));
      if (node.children.isNotEmpty) _flatten(node.children, depth + 1, out);
    }
  }

  Future<void> _toggleBookmark() async {
    await _lib.toggleBookmark(widget.book, _page);
    if (mounted) setState(() {});
  }

  Future<String?> _composeNote({String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(initial.isEmpty ? 'Note on page $_page' : 'Edit note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 6,
          minLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'What stood out?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _addNote() async {
    final text = await _composeNote();
    if (text == null || text.trim().isEmpty) return;
    await _lib.addNote(widget.book, _page, text);
    if (mounted) setState(() {});
  }

  Future<void> _notesSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Silk.panel,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.94,
          expand: false,
          builder: (context, scrollController) {
            final notes = widget.book.notes;
            final marks = widget.book.bookmarks;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 8, 10),
                  child: Row(
                    children: [
                      Text('NOTES',
                          style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      if (notes.isNotEmpty || marks.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.copy_all_outlined, size: 20),
                          tooltip: 'Copy all as Markdown',
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(
                                text: _lib.exportNotes(widget.book)));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Copied to clipboard')),
                              );
                            }
                          },
                        ),
                      IconButton(
                        icon: const Icon(Icons.add, size: 22),
                        tooltip: 'Note on this page',
                        onPressed: () async {
                          Navigator.pop(sheetContext);
                          await _addNote();
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: (notes.isEmpty && marks.isEmpty)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              'Nothing marked yet.\n'
                              'Bookmark a page, or add a note.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        )
                      : ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.only(bottom: 24),
                          children: [
                            if (marks.isNotEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 14, 20, 6),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final p in marks)
                                      InputChip(
                                        backgroundColor: Silk.card,
                                        side: const BorderSide(
                                            color: Silk.line),
                                        label: Text('p. $p'),
                                        onPressed: () {
                                          Navigator.pop(sheetContext);
                                          _controller.goToPage(pageNumber: p);
                                        },
                                        onDeleted: () async {
                                          await _lib.toggleBookmark(
                                              widget.book, p);
                                          setSheetState(() {});
                                          if (mounted) setState(() {});
                                        },
                                        deleteIcon:
                                            const Icon(Icons.close, size: 16),
                                      ),
                                  ],
                                ),
                              ),
                            for (final note in List<Note>.from(notes))
                              Dismissible(
                                key: ValueKey(note.id),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  color: Silk.card,
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 24),
                                  child: const Icon(Icons.delete_outline),
                                ),
                                onDismissed: (_) async {
                                  await _lib.deleteNote(widget.book, note);
                                  setSheetState(() {});
                                  if (mounted) setState(() {});
                                },
                                child: ListTile(
                                  title: Text(
                                    note.text,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                  subtitle: Text('p. ${note.page}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20),
                                    tooltip: 'Delete note',
                                    onPressed: () async {
                                      await _lib.deleteNote(
                                          widget.book, note);
                                      setSheetState(() {});
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    _controller
                                        .goToPage(pageNumber: note.page);
                                  },
                                  onLongPress: () async {
                                    final edited = await _composeNote(
                                        initial: note.text);
                                    if (edited == null) return;
                                    await _lib.editNote(
                                        widget.book, note, edited);
                                    setSheetState(() {});
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _contentsSheet() async {
    final flat = <(PdfOutlineNode, int)>[];
    _flatten(_outline, 0, flat);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Silk.panel,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Row(
                children: [
                  Text('CONTENTS',
                      style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  if (flat.isNotEmpty)
                    Text('${flat.length}',
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: flat.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'This PDF has no bookmarks.\n'
                          'Use Go to page instead.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: flat.length,
                      itemBuilder: (context, i) {
                        final (node, depth) = flat[i];
                        final page = node.dest?.pageNumber;
                        return InkWell(
                          onTap: node.dest == null
                              ? null
                              : () {
                                  Navigator.pop(sheetContext);
                                  _controller.goToDest(node.dest);
                                },
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                                20.0 + depth * 18, 12, 20, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    node.title,
                                    style: depth == 0
                                        ? Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                        : Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (page != null) ...[
                                  const SizedBox(width: 12),
                                  Text('$page',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pageThemeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Silk.panel,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Row(
                  children: [
                    Text('PAGE',
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
              ),
              for (final t in ReaderTheme.values)
                ListTile(
                  leading: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: t.swatch,
                      shape: BoxShape.circle,
                      border: Border.all(color: Silk.line),
                    ),
                  ),
                  title: Text(t.label),
                  subtitle: Text(
                    t.description,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  trailing: t == _lib.readerTheme
                      ? const Icon(Icons.check, color: Silk.chromeBright)
                      : null,
                  onTap: () async {
                    await _lib.setReaderTheme(t);
                    setSheetState(() {});
                    if (mounted) setState(() {});
                  },
                ),
              const Divider(height: 24),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    const Icon(Icons.brightness_low, size: 18),
                    Expanded(
                      child: Slider(
                        value: _lib.readerBrightness,
                        min: 0.45,
                        max: 1.0,
                        activeColor: Silk.chromeBright,
                        inactiveColor: Silk.line,
                        onChanged: (v) {
                          _lib.readerBrightness = v;
                          setSheetState(() {});
                          setState(() {});
                        },
                        onChangeEnd: (v) => _lib.setReaderBrightness(v),
                      ),
                    ),
                    const Icon(Icons.brightness_high, size: 18),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Silk.black,
      appBar: _chromeVisible
          ? AppBar(
              title: _searching
                  ? TextField(
                      controller: _searchController,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      style: Theme.of(context).textTheme.bodyLarge,
                      decoration: const InputDecoration(
                        hintText: 'Search this book',
                        border: InputBorder.none,
                      ),
                      onChanged: _onSearchChanged,
                      onSubmitted: (_) => _searcher?.goToNextMatch(),
                    )
                  : Text(
                      widget.book.title,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
              actions: _searching
                  ? [
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: _toggleSearch,
                      ),
                    ]
                  : [
                      // Three buttons plus an overflow menu. Six across is
                      // wider than a phone and squeezes the title to nothing.
                      IconButton(
                        icon: const Icon(Icons.search),
                        tooltip: 'Search',
                        onPressed: _ready ? _toggleSearch : null,
                      ),
                      IconButton(
                        icon: Icon(
                          widget.book.bookmarks.contains(_page)
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                        ),
                        tooltip: 'Bookmark this page',
                        onPressed: _ready ? _toggleBookmark : null,
                      ),
                      IconButton(
                        icon: Icon(_lib.readerTheme.icon),
                        tooltip: 'Page theme',
                        onPressed: _pageThemeSheet,
                      ),
                      PopupMenuButton<String>(
                        color: Silk.panel,
                        enabled: _ready,
                        onSelected: (v) {
                          switch (v) {
                            case 'notes':
                              _notesSheet();
                            case 'contents':
                              _contentsSheet();
                            case 'page':
                              _jumpToPage();
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'notes',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.edit_note),
                              title: Text('Notes'),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'contents',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.toc),
                              title: Text('Contents'),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'page',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.tag_outlined),
                              title: Text('Go to page'),
                            ),
                          ),
                        ],
                      ),
                    ],
            )
          : null,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _toggleChrome,
                child: _error != null ? _errorView() : _viewer(),
              ),
            ),
            if (!_ready && _error == null)
              const Positioned.fill(
                child: IgnorePointer(
                  child: SilkLoadingView(message: 'OPENING'),
                ),
              ),
            if (_chromeVisible && _ready)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_searching) _searchBar(),
                    _statusBar(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _viewer() {
    final theme = _lib.readerTheme;
    return ColorFiltered(
      colorFilter: theme.filter(_lib.readerBrightness),
      child: _rawViewer(theme),
    );
  }

  Widget _rawViewer(ReaderTheme theme) {
    return PdfViewer.file(
      widget.book.filePath,
      controller: _controller,
      initialPageNumber: widget.book.lastPage,
      params: PdfViewerParams(
        backgroundColor: theme.surroundBeforeFilter,
        margin: 6,
        pagePaintCallbacks: [
          if (_searcher != null) _searcher!.pageTextMatchPaintCallback,
        ],
        onPageChanged: _onPageChanged,
        onViewerReady: (document, controller) async {
          if (!mounted) return;
          setState(() {
            _ready = true;
            _pageCount = document.pages.length;
            _searcher ??= PdfTextSearcher(_controller)
              ..addListener(_onSearchUpdate);
          });

          // Not every PDF has bookmarks, and a malformed outline shouldn't
          // take the reader down with it.
          try {
            final outline = await document.loadOutline();
            if (mounted) setState(() => _outline = outline);
          } catch (_) {
            // Leave it empty; the button reports the absence.
          }
          if (widget.book.pageCount != _pageCount) {
            widget.book.pageCount = _pageCount;
            unawaited(_lib.save());
          }
        },
        errorBannerBuilder: (context, error, stackTrace, documentRef) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _error = error.toString());
          });
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.broken_image_outlined,
                size: 48, color: Silk.chromeDim),
            const SizedBox(height: 18),
            Text(
              'This PDF would not open',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              _error ?? '',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchBar() {
    final searcher = _searcher;
    if (searcher == null) return const SizedBox.shrink();

    final total = searcher.matches.length;
    final index = searcher.currentIndex;
    final query = _searchController.text.trim();

    final String label;
    if (query.length < 2) {
      label = 'Type at least two letters';
    } else if (total == 0) {
      label = 'No matches';
    } else {
      label = '${(index ?? 0) + 1} of $total';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: const BoxDecoration(
        color: Silk.panel,
        border: Border(top: BorderSide(color: Silk.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up, size: 20),
            onPressed: total == 0 ? null : searcher.goToPrevMatch,
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down, size: 20),
            onPressed: total == 0 ? null : searcher.goToNextMatch,
          ),
        ],
      ),
    );
  }

  Widget _statusBar() {
    final pct = _pageCount > 1
        ? ((_page - 1) / (_pageCount - 1) * 100).clamp(0, 100).round()
        : 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: const BoxDecoration(
        color: Silk.panel,
        border: Border(top: BorderSide(color: Silk.line)),
      ),
      child: Row(
        children: [
          Text(
            _pageCount > 0 ? '$_page / $_pageCount' : '$_page',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: LinearProgressIndicator(
              value: _pageCount > 1 ? (_page - 1) / (_pageCount - 1) : 0,
              minHeight: 2,
              backgroundColor: Silk.line,
              valueColor: const AlwaysStoppedAnimation(Silk.chromeBright),
            ),
          ),
          const SizedBox(width: 14),
          Text('$pct%', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
