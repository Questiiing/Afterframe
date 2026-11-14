/// 豆瓣 / IMDb 分数缓存，挂在 `collection_items.id` 上。
class TitleRating {
  const TitleRating({
    required this.itemId,
    this.doubanId,
    this.doubanRating,
    this.imdbId,
    this.imdbRating,
    required this.updatedAt,
    this.attemptedAt,
  });

  factory TitleRating.fromDb(Map<String, dynamic> row) => TitleRating(
        itemId: row['item_id'] as int,
        doubanId: row['douban_id'] as String?,
        doubanRating: (row['douban_rating'] as num?)?.toDouble(),
        imdbId: row['imdb_id'] as String?,
        imdbRating: (row['imdb_rating'] as num?)?.toDouble(),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['updated_at'] as int?) ?? 0,
        ),
        attemptedAt: row['attempted_at'] is int
            ? DateTime.fromMillisecondsSinceEpoch(row['attempted_at'] as int)
            : null,
      );

  final int itemId;
  final String? doubanId;

  /// 十分制；null = 没抓到。
  final double? doubanRating;
  final String? imdbId;

  /// 十分制；null = 没抓到。
  final double? imdbRating;
  final DateTime updatedAt;
  final DateTime? attemptedAt;

  bool get isEmpty => doubanRating == null && imdbRating == null;

  Map<String, Object?> toDb() => <String, Object?>{
        'item_id': itemId,
        'douban_id': doubanId,
        'douban_rating': doubanRating,
        'imdb_id': imdbId,
        'imdb_rating': imdbRating,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'attempted_at': attemptedAt?.millisecondsSinceEpoch,
      };
}
