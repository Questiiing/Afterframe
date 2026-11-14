/// 一部片子在外部评分站上的成绩。null 表示没拿到。
class ExternalRatings {
  const ExternalRatings({
    this.doubanId,
    this.doubanRating,
    this.imdbId,
    this.imdbRating,
    this.error,
  });

  final String? doubanId;

  /// 0.0–10.0，豆瓣十分制。
  final double? doubanRating;

  /// 形如 tt0111161。
  final String? imdbId;

  /// 0.0–10.0，IMDb 十分制。
  final double? imdbRating;

  /// 抓取失败时的简短原因（给 UI 用），成功为 null。
  final String? error;

  bool get isEmpty => doubanRating == null && imdbRating == null;
}

/// 豆瓣 subject_suggest 返回的一条候选。
class DoubanSuggestion {
  const DoubanSuggestion({
    required this.id,
    required this.title,
    this.subTitle,
    this.year,
    this.type,
  });

  final String id; // '1292052'
  final String title; // '肖申克的救赎'
  final String? subTitle; // 'The Shawshank Redemption'
  final int? year;
  final String? type; // 'movie' / 'tv'
}
