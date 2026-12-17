import 'dart:io';

import 'package:flutter/material.dart';

import '../models/book.dart';
import '../services/library.dart';
import '../theme.dart';
import '../widgets/motes.dart';
import '../widgets/silk_loader.dart';
import 'reader_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _lib = Library.instance;
  final _searchController = TextEditingController();
  bool _searching = false;
  bool _importing = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Book> get _visible => _lib.search(_query);

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final (added, skipped) = await _lib.importBooks();
      if (added == 0 && skipped == 0) return; // cancelled
      final parts = <String>[
        if (added > 0) '$added added',
        if (skipped > 0) '$skipped skipped',
      ];
      _say(parts.join(', '));
    } catch (e) {
      _say('Import failed: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _open(Book book) async {
    await _lib.touch(book);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ReaderScreen(book: book)),
    );
    if (mounted) {
      setState(_lib.applySort);
    }
  }

  Future<void> _actions(Book book) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Silk.panel,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Text(
                book.title,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(
                book.favorite ? Icons.star : Icons.star_border,
                color: book.favorite ? Silk.chromeBright : Silk.chrome,
              ),
              title: Text(book.favorite ? 'Unfavourite' : 'Favourite'),
              onTap: () => Navigator.pop(context, 'fav'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit title and author'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            if (book.started)
              ListTile(
                leading: const Icon(Icons.restart_alt),
                title: const Text('Reset progress'),
                onTap: () => Navigator.pop(context, 'reset'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove from library'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (action == null || !mounted) return;

    switch (action) {
      case 'fav':
        await _lib.toggleFavorite(book);
        setState(() {});
      case 'edit':
        await _edit(book);
      case 'reset':
        await _lib.updateProgress(book, 1);
        setState(() {});
      case 'delete':
        await _confirmDelete(book);
    }
  }

  Future<void> _edit(Book book) async {
    final titleController = TextEditingController(text: book.title);
    final authorController = TextEditingController(text: book.author);

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: authorController,
              decoration: const InputDecoration(labelText: 'Author'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      await _lib.rename(book, titleController.text, authorController.text);
      if (mounted) setState(() {});
    }
    titleController.dispose();
    authorController.dispose();
  }

  Future<void> _confirmDelete(Book book) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove book?'),
        content: Text(
          'This deletes the copy Silkbound made of "${book.title}". '
          'Your original file is untouched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _lib.remove(book);
      if (mounted) setState(() {});
    }
  }

  Future<void> _rebuildCovers() async {
    if (_lib.books.isEmpty || _importing) return;
    setState(() => _importing = true);
    try {
      final done = await _lib.rebuildCovers();
      _say('Rebuilt $done of ${_lib.books.length} covers');
    } catch (e) {
      _say('Could not rebuild covers: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _pickSort() async {
    final choice = await showModalBottomSheet<BookSort>(
      context: context,
      backgroundColor: Silk.panel,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in BookSort.values)
              ListTile(
                title: Text(s.label),
                trailing: s == _lib.sort
                    ? const Icon(Icons.check, color: Silk.chromeBright)
                    : null,
                onTap: () => Navigator.pop(context, s),
              ),
          ],
        ),
      ),
    );
    if (choice != null) {
      await _lib.setSort(choice);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = _visible;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: const InputDecoration(
                  hintText: 'Search the library',
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('SILKBOUND'),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _searchController.clear();
                _query = '';
              }
            }),
          ),
          if (!_searching) ...[
            IconButton(
              icon: const Icon(Icons.sort),
              onPressed: _pickSort,
            ),
            PopupMenuButton<String>(
              color: Silk.panel,
              onSelected: (v) {
                if (v == 'covers') _rebuildCovers();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'covers',
                  child: Text('Rebuild covers'),
                ),
              ],
            ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _importing ? null : _import,
        icon: _importing
            ? const SilkLoader(size: 20)
            : const Icon(Icons.add),
        label: Text(_importing ? 'Importing' : 'Add books'),
      ),
      body: MoteField(
        child: books.isEmpty ? _empty() : _grid(books),
      ),
    );
  }

  Widget _empty() {
    final searching = _query.isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              searching ? Icons.search_off : Icons.auto_stories_outlined,
              size: 56,
              color: Silk.chromeDim,
            ),
            const SizedBox(height: 20),
            Text(
              searching ? 'Nothing matches' : 'The shelf is empty',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              searching
                  ? 'Try a different word.'
                  : 'Add a PDF to begin.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<Book> books) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 20,
        childAspectRatio: 0.66,
      ),
      itemCount: books.length,
      itemBuilder: (context, i) => _BookTile(
        book: books[i],
        onTap: () => _open(books[i]),
        onLongPress: () => _actions(books[i]),
      ),
    );
  }
}

class _BookTile extends StatelessWidget {
  const _BookTile({
    required this.book,
    required this.onTap,
    required this.onLongPress,
  });

  final Book book;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final hasCover = Library.fileExists(book.coverPath);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Silk.card,
                    border: Border.all(color: Silk.line),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: hasCover
                      ? Image.file(
                          File(book.coverPath!),
                          fit: BoxFit.contain,
                          // Grid cells are ~200px wide; decoding at full size
                          // is what blows the cache.
                          cacheWidth: 400,
                          errorBuilder: (_, _, _) => _placeholder(context),
                        )
                      : _placeholder(context),
                ),
                if (book.favorite)
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: Icon(Icons.star, size: 18, color: Silk.chromeBright),
                  ),
                if (book.started)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(
                      value: book.progress,
                      minHeight: 3,
                      backgroundColor: Colors.black45,
                      valueColor:
                          const AlwaysStoppedAnimation(Silk.chromeBright),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (book.author.isNotEmpty)
            Text(
              book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      color: Silk.card,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(14),
      child: Text(
        book.title,
        textAlign: TextAlign.center,
        maxLines: 5,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: 'Cinzel',
          fontSize: 13,
          height: 1.5,
          letterSpacing: 1.1,
          color: Silk.chromeDim,
        ),
      ),
    );
  }
}
