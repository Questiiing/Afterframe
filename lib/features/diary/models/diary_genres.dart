enum DiaryGenre {
  mystery('悬疑', 9648, 'mystery'),
  thriller('惊悚', 53, 'thriller'),
  comedy('喜剧', 35, 'comedy'),
  romance('爱情', 10749, 'romance'),
  drama('剧情', 18, 'drama'),
  action('动作', 28, 'action'),
  adventure('冒险', 12, 'adventure'),
  animation('动画', 16, 'animation'),
  crime('犯罪', 80, 'crime'),
  documentary('纪录片', 99, 'documentary'),
  family('家庭', 10751, 'family'),
  fantasy('奇幻', 14, 'fantasy'),
  history('历史', 36, 'history'),
  horror('恐怖', 27, 'horror'),
  music('音乐', 10402, 'music'),
  scienceFiction('科幻', 878, 'science fiction'),
  war('战争', 10752, 'war'),
  western('西部', 37, 'western');

  const DiaryGenre(this.label, this.tmdbId, this.english);

  final String label;
  final int tmdbId;
  final String english;

  static Iterable<DiaryGenre> fromMetadata(String value) sync* {
    final String key = value.trim().toLowerCase();
    switch (key) {
      case '10759':
      case '动作冒险':
      case '动作与冒险':
      case 'action & adventure':
        yield action;
        yield adventure;
        return;
      case '10765':
      case '科幻奇幻':
      case '科幻与奇幻':
      case 'sci-fi & fantasy':
        yield scienceFiction;
        yield fantasy;
        return;
      case '10768':
      case '战争政治':
      case '战争与政治':
      case 'war & politics':
        yield war;
        return;
    }
    yield* values.where(
      (DiaryGenre genre) =>
          key == genre.label ||
          key == genre.english ||
          key == '${genre.tmdbId}',
    );
  }
}

class DiaryGenres {
  const DiaryGenres({
    this.primary = const <DiaryGenre>{},
    this.secondary = const <DiaryGenre>{},
  });

  factory DiaryGenres.fromMetadata(Iterable<String> values) {
    final Set<DiaryGenre> genres = values
        .expand(DiaryGenre.fromMetadata)
        .toSet();
    if (genres.isEmpty) return const DiaryGenres();
    final DiaryGenre main =
        genres.first == DiaryGenre.action && genres.contains(DiaryGenre.comedy)
        ? DiaryGenre.comedy
        : genres.first;
    return DiaryGenres(
      primary: <DiaryGenre>{main},
      secondary: genres..remove(main),
    );
  }

  final Set<DiaryGenre> primary;
  final Set<DiaryGenre> secondary;

  bool contains(DiaryGenre genre) =>
      primary.contains(genre) || secondary.contains(genre);
}
