/// One viewing of a title — the unit 余帧 records. A film watched twice has
/// two rows; the card shows the newest one and the calendar shows both days.
class WatchEntry {
  const WatchEntry({
    this.id = 0,
    required this.itemId,
    required this.watchedOn,
    this.rating,
    this.note,
    required this.createdAt,
  });

  factory WatchEntry.fromDb(Map<String, dynamic> row) => WatchEntry(
        id: row['id'] as int,
        itemId: row['item_id'] as int,
        watchedOn: DateTime.parse(row['watched_on'] as String),
        rating: (row['rating'] as num?)?.toDouble(),
        note: row['note'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (row['created_at'] as int?) ?? 0,
        ),
      );

  final int id;

  /// `collection_items.id` this viewing belongs to.
  final int itemId;

  /// Local calendar day of the viewing, midnight-normalised.
  final DateTime watchedOn;

  /// 0.0–10.0 with one decimal; null when the viewing was not rated.
  final double? rating;

  /// Free-text note for this viewing.
  final String? note;

  final DateTime createdAt;

  bool get hasRating => rating != null;

  bool get hasNote => note != null && note!.trim().isNotEmpty;

  /// `yyyy-MM-dd` — the stored form of [watchedOn].
  static String dateKey(DateTime day) {
    final String m = day.month.toString().padLeft(2, '0');
    final String d = day.day.toString().padLeft(2, '0');
    return '${day.year}-$m-$d';
  }

  /// Drops the time of day in local time.
  static DateTime dayOnly(DateTime day) =>
      DateTime(day.year, day.month, day.day);

  WatchEntry copyWith({
    int? id,
    int? itemId,
    DateTime? watchedOn,
    double? rating,
    bool clearRating = false,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
  }) =>
      WatchEntry(
        id: id ?? this.id,
        itemId: itemId ?? this.itemId,
        watchedOn: watchedOn ?? this.watchedOn,
        rating: clearRating ? null : (rating ?? this.rating),
        note: clearNote ? null : (note ?? this.note),
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, Object?> toDb() => <String, Object?>{
        'item_id': itemId,
        'watched_on': dateKey(watchedOn),
        'rating': rating,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
      };
}

/// Aggregated viewing facts for one card.
class WatchStats {
  const WatchStats({
    required this.count,
    this.lastWatchedOn,
    this.lastRating,
  });

  static const WatchStats empty = WatchStats(count: 0);

  final int count;
  final DateTime? lastWatchedOn;
  final double? lastRating;

  /// 1 for the first viewing, 2 after one rewatch.
  int get rewatchCount => count <= 1 ? 0 : count - 1;

  bool get hasRating => lastRating != null;
}
