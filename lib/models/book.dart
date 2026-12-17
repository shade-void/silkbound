import 'note.dart';

/// A single book in the library.
///
/// [filePath] always points at a copy inside the app's own storage, never at
/// the path file_picker handed us — Android is free to delete those.
class Book {
  Book({
    required this.id,
    required this.title,
    required this.filePath,
    this.author = '',
    this.coverPath,
    this.pageCount = 0,
    this.lastPage = 1,
    this.favorite = false,
    required this.addedAt,
    this.lastOpenedAt,
    List<Note>? notes,
    List<int>? bookmarks,
  })  : notes = notes ?? [],
        bookmarks = bookmarks ?? [];

  final String id;
  String title;
  String author;
  final String filePath;
  String? coverPath;
  int pageCount;

  /// 1-based, matching pdfrx's page numbering.
  int lastPage;

  bool favorite;
  final DateTime addedAt;
  DateTime? lastOpenedAt;

  final List<Note> notes;

  /// Page numbers the reader marked, kept sorted.
  final List<int> bookmarks;

  /// 0.0 to 1.0, for the progress bar under each cover.
  double get progress {
    if (pageCount <= 1) return 0;
    return ((lastPage - 1) / (pageCount - 1)).clamp(0.0, 1.0);
  }

  bool get started => lastPage > 1;
  bool get finished => pageCount > 0 && lastPage >= pageCount;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'filePath': filePath,
        'coverPath': coverPath,
        'pageCount': pageCount,
        'lastPage': lastPage,
        'favorite': favorite,
        'addedAt': addedAt.toIso8601String(),
        'lastOpenedAt': lastOpenedAt?.toIso8601String(),
        'notes': notes.map((n) => n.toJson()).toList(),
        'bookmarks': bookmarks,
      };

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: j['id'] as String,
        title: j['title'] as String? ?? 'Untitled',
        author: j['author'] as String? ?? '',
        filePath: j['filePath'] as String,
        coverPath: j['coverPath'] as String?,
        pageCount: (j['pageCount'] as num?)?.toInt() ?? 0,
        lastPage: (j['lastPage'] as num?)?.toInt() ?? 1,
        favorite: j['favorite'] as bool? ?? false,
        addedAt:
            DateTime.tryParse(j['addedAt'] as String? ?? '') ?? DateTime.now(),
        lastOpenedAt: j['lastOpenedAt'] == null
            ? null
            : DateTime.tryParse(j['lastOpenedAt'] as String),
        notes: (j['notes'] as List<dynamic>?)
                ?.map((e) => Note.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        bookmarks: (j['bookmarks'] as List<dynamic>?)
                ?.map((e) => (e as num).toInt())
                .toList() ??
            [],
      );
}

/// How the library grid is ordered.
enum BookSort { recent, title, author, added, progress }

extension BookSortLabel on BookSort {
  String get label => switch (this) {
        BookSort.recent => 'Last read',
        BookSort.title => 'Title',
        BookSort.author => 'Author',
        BookSort.added => 'Date added',
        BookSort.progress => 'Progress',
      };
}
