import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';
import '../models/note.dart';
import '../models/reader_theme.dart';

/// The whole library, held in memory and mirrored to SharedPreferences.
///
/// Deliberately not a ChangeNotifier — screens call a method, await it, then
/// setState. Fewer moving parts to reason about.
class Library {
  Library._();
  static final Library instance = Library._();

  static const _storeKey = 'silkbound_books_v1';
  static const _sortKey = 'silkbound_sort_v1';
  static const _themeKey = 'silkbound_reader_theme_v1';
  static const _brightKey = 'silkbound_reader_brightness_v1';

  final List<Book> books = [];
  BookSort sort = BookSort.recent;

  // Reading preferences are global, not per-book — you want the same page
  // treatment everywhere, the way a physical lamp works.
  ReaderTheme readerTheme = ReaderTheme.paper;
  double readerBrightness = 1.0;

  late Directory _booksDir;
  late Directory _coversDir;

  /// Cached existsSync results — calling File.existsSync() inside a grid
  /// builder skips frames badly. Same lesson as Silkharp.
  static final Map<String, bool> _exists = {};

  static bool fileExists(String? path) {
    if (path == null || path.isEmpty) return false;
    return _exists[path] ??= File(path).existsSync();
  }

  static void forgetExists(String? path) {
    if (path != null) _exists.remove(path);
  }

  Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    _booksDir = Directory(p.join(docs.path, 'books'));
    _coversDir = Directory(p.join(docs.path, 'covers'));
    await _booksDir.create(recursive: true);
    await _coversDir.create(recursive: true);

    final prefs = await SharedPreferences.getInstance();

    final sortName = prefs.getString(_sortKey);
    if (sortName != null) {
      sort = BookSort.values.firstWhere(
        (s) => s.name == sortName,
        orElse: () => BookSort.recent,
      );
    }

    final themeName = prefs.getString(_themeKey);
    if (themeName != null) {
      readerTheme = ReaderTheme.values.firstWhere(
        (t) => t.name == themeName,
        orElse: () => ReaderTheme.paper,
      );
    }
    readerBrightness = prefs.getDouble(_brightKey) ?? 1.0;

    final raw = prefs.getString(_storeKey);
    books.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        for (final e in list) {
          books.add(Book.fromJson(e as Map<String, dynamic>));
        }
      } catch (_) {
        // Corrupt store — start clean rather than crash on launch.
      }
    }
    applySort();
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storeKey,
      jsonEncode(books.map((b) => b.toJson()).toList()),
    );
    await prefs.setString(_sortKey, sort.name);
    await prefs.setString(_themeKey, readerTheme.name);
    await prefs.setDouble(_brightKey, readerBrightness);
  }

  Future<void> setReaderTheme(ReaderTheme t) async {
    readerTheme = t;
    await save();
  }

  Future<void> setReaderBrightness(double v) async {
    readerBrightness = v.clamp(0.45, 1.0);
    await save();
  }

  void applySort() {
    switch (sort) {
      case BookSort.recent:
        books.sort((a, b) {
          final at = a.lastOpenedAt ?? a.addedAt;
          final bt = b.lastOpenedAt ?? b.addedAt;
          return bt.compareTo(at);
        });
      case BookSort.title:
        books.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      case BookSort.author:
        books.sort(
            (a, b) => a.author.toLowerCase().compareTo(b.author.toLowerCase()));
      case BookSort.added:
        books.sort((a, b) => b.addedAt.compareTo(a.addedAt));
      case BookSort.progress:
        books.sort((a, b) => b.progress.compareTo(a.progress));
    }
  }

  Future<void> setSort(BookSort s) async {
    sort = s;
    applySort();
    await save();
  }

  // ------------------------------------------------------------------ import

  /// Returns (added, skipped). Skipped counts non-PDFs and duplicates.
  Future<(int, int)> importBooks() async {
    // file_picker v12: returns a List<PlatformFile> directly, empty on cancel.
    // Called bare — v12 regrouped the optional params per platform, and we do
    // our own .pdf check below anyway (Android's MIME filtering is unreliable,
    // same reason Silkharp checks .lrc by hand).
    final picked = await FilePicker.pickFiles();
    if (picked.isEmpty) return (0, 0);

    var added = 0;
    var skipped = 0;

    for (final file in picked) {
      final src = file.path;
      if (src == null) {
        skipped++;
        continue;
      }
      if (p.extension(src).toLowerCase() != '.pdf') {
        skipped++;
        continue;
      }
      final book = await _ingest(src, file.name);
      if (book == null) {
        skipped++;
      } else {
        books.add(book);
        added++;
      }
    }

    if (added > 0) {
      applySort();
      await save();
    }
    return (added, skipped);
  }

  Future<Book?> _ingest(String sourcePath, String originalName) async {
    try {
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      final dest = p.join(_booksDir.path, '$id.pdf');

      // Copy, don't reference. file_picker hands back a cache path that
      // Android may clear at any time.
      await File(sourcePath).copy(dest);

      var title = p.basenameWithoutExtension(originalName).trim();
      var author = '';
      var pageCount = 0;

      try {
        final doc = await PdfDocument.openFile(dest);
        pageCount = doc.pages.length;
        await doc.dispose();
      } catch (_) {
        // Unreadable PDF — still import it; the reader will report the problem.
      }

      final cover = await _renderCover(dest, id);

      // "Author - Title.pdf" is a common enough filename convention to honour.
      final dashParts = title.split(' - ');
      if (dashParts.length >= 2) {
        author = dashParts.first.trim();
        title = dashParts.sublist(1).join(' - ').trim();
      }

      return Book(
        id: id,
        title: title.isEmpty ? 'Untitled' : title,
        author: author,
        filePath: dest,
        coverPath: cover,
        pageCount: pageCount,
        addedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Render page 1 to a PNG for the grid. Failure is non-fatal — the grid
  /// falls back to a typographic placeholder.
  Future<String?> _renderCover(String pdfPath, String id) async {
    PdfDocument? doc;
    try {
      doc = await PdfDocument.openFile(pdfPath);
      if (doc.pages.isEmpty) return null;
      final page = doc.pages.first;

      const targetWidth = 400.0;
      final scale = targetWidth / page.width;
      final w = targetWidth.round();
      final h = (page.height * scale).round();

      // fullWidth/fullHeight are the virtual size of the WHOLE page; x/y/width/
      // height are the sub-area taken from it. Passing them equal renders the
      // entire page scaled to w x h. Omitting them crops the top-left corner.
      final rendered = await page.render(
        x: 0,
        y: 0,
        width: w,
        height: h,
        fullWidth: w.toDouble(),
        fullHeight: h.toDouble(),
      );
      if (rendered == null) return null;

      final png = await _pixelsToPng(rendered.pixels, w, h);
      rendered.dispose();
      if (png == null) return null;

      final out = p.join(_coversDir.path, '$id.png');
      await File(out).writeAsBytes(png);
      return out;
    } catch (_) {
      return null;
    } finally {
      await doc?.dispose();
    }
  }

  Future<Uint8List?> _pixelsToPng(Uint8List rgba, int w, int h) async {
    try {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        rgba,
        w,
        h,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      final image = await completer.future;
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Re-render every cover with the corrected call. Returns how many succeeded.
  Future<int> rebuildCovers() async {
    var done = 0;
    for (final book in books) {
      final old = book.coverPath;
      if (old != null) {
        forgetExists(old);
        try {
          final f = File(old);
          if (f.existsSync()) await f.delete();
        } catch (_) {}
      }
      final fresh = await _renderCover(book.filePath, book.id);
      book.coverPath = fresh;
      forgetExists(fresh);
      if (fresh != null) done++;
    }
    await save();
    return done;
  }

  // ------------------------------------------------------------------ mutate

  Future<Note> addNote(Book book, int page, String text) async {
    final note = Note(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      page: page,
      text: text.trim(),
      createdAt: DateTime.now(),
    );
    book.notes.add(note);
    book.notes.sort((a, b) => a.page.compareTo(b.page));
    await save();
    return note;
  }

  Future<void> editNote(Book book, Note note, String text) async {
    note.text = text.trim();
    await save();
  }

  Future<void> deleteNote(Book book, Note note) async {
    book.notes.removeWhere((n) => n.id == note.id);
    await save();
  }

  Future<void> toggleBookmark(Book book, int page) async {
    if (book.bookmarks.contains(page)) {
      book.bookmarks.remove(page);
    } else {
      book.bookmarks.add(page);
      book.bookmarks.sort();
    }
    await save();
  }

  /// Notes and bookmarks as Markdown, for copying out of the app.
  String exportNotes(Book book) {
    final buffer = StringBuffer()
      ..writeln('# ${book.title}')
      ..writeln(book.author.isEmpty ? '' : '_${book.author}_')
      ..writeln();

    if (book.bookmarks.isNotEmpty) {
      buffer
        ..writeln('## Bookmarks')
        ..writeln()
        ..writeln(book.bookmarks.map((p) => 'p. $p').join(', '))
        ..writeln();
    }

    if (book.notes.isNotEmpty) {
      buffer
        ..writeln('## Notes')
        ..writeln();
      for (final n in book.notes) {
        buffer
          ..writeln('**p. ${n.page}**')
          ..writeln()
          ..writeln(n.text)
          ..writeln();
      }
    }
    return buffer.toString().trimRight();
  }

  Future<void> updateProgress(Book book, int page) async {
    if (page == book.lastPage) return;
    book.lastPage = page;
    book.lastOpenedAt = DateTime.now();
    await save();
  }

  Future<void> touch(Book book) async {
    book.lastOpenedAt = DateTime.now();
    await save();
  }

  Future<void> rename(Book book, String title, String author) async {
    book.title = title.trim().isEmpty ? book.title : title.trim();
    book.author = author.trim();
    applySort();
    await save();
  }

  Future<void> toggleFavorite(Book book) async {
    book.favorite = !book.favorite;
    await save();
  }

  Future<void> remove(Book book) async {
    books.removeWhere((b) => b.id == book.id);
    forgetExists(book.filePath);
    forgetExists(book.coverPath);
    for (final path in [book.filePath, book.coverPath]) {
      if (path == null) continue;
      try {
        final f = File(path);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    await save();
  }

  List<Book> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return books;
    return books
        .where((b) =>
            b.title.toLowerCase().contains(q) ||
            b.author.toLowerCase().contains(q))
        .toList();
  }
}
