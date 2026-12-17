/// A note attached to a page of a book.
///
/// Anchored to a page rather than to a text range on purpose: this works on
/// scanned books with no text layer, which text-range anchoring cannot.
class Note {
  Note({
    required this.id,
    required this.page,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final int page;
  String text;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'page': page,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> j) => Note(
        id: j['id'] as String,
        page: (j['page'] as num?)?.toInt() ?? 1,
        text: j['text'] as String? ?? '',
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}
