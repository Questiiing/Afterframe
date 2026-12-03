import 'dart:async';

import 'package:core/models/media_type.dart';
import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/tv_show.dart';
import 'package:core/models/watch_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/tmdb_api.dart';
import '../../../core/database/database_service.dart';
import '../../settings/providers/profile_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../data/diary_rating_service.dart';
import '../data/diary_repository.dart';
import '../models/diary_film.dart';
import '../models/diary_genres.dart';

/// Home-grid order. All descending except by title.
enum DiarySort { lastWatched, myRating, doubanRating, title }

extension DiarySortLabel on DiarySort {
  String get label => switch (this) {
        DiarySort.lastWatched => '最近看完',
        DiarySort.myRating => '我的评分',
        DiarySort.doubanRating => '豆瓣评分',
        DiarySort.title => '片名',
      };
}

/// [DiarySort] applied in place — the grid pages over the sorted list.
List<DiaryFilm> sortDiaryFilms(List<DiaryFilm> films, DiarySort sort) {
  final List<DiaryFilm> sorted = List<DiaryFilm>.of(films);
  int byLatest(DiaryFilm a, DiaryFilm b) {
    final DateTime? da = a.lastWatchedOn;
    final DateTime? db = b.lastWatchedOn;
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return db.compareTo(da);
  }

  sorted.sort((DiaryFilm a, DiaryFilm b) {
    switch (sort) {
      case DiarySort.lastWatched:
        final int c = byLatest(a, b);
        return c != 0 ? c : a.title.compareTo(b.title);
      case DiarySort.myRating:
        final double ra = a.myRating ?? -1;
        final double rb = b.myRating ?? -1;
        if (ra != rb) return rb.compareTo(ra);
        return byLatest(a, b);
      case DiarySort.doubanRating:
        final double ra = a.doubanRating ?? -1;
        final double rb = b.doubanRating ?? -1;
        if (ra != rb) return rb.compareTo(ra);
        return byLatest(a, b);
      case DiarySort.title:
        return a.title.compareTo(b.title);
    }
  });
  return sorted;
}

final Provider<DiaryRepository> diaryRepositoryProvider =
    Provider<DiaryRepository>((Ref ref) {
  return DiaryRepository(ref.watch(databaseServiceProvider));
});

final NotifierProvider<DiarySortNotifier, DiarySort> diarySortProvider =
    NotifierProvider<DiarySortNotifier, DiarySort>(DiarySortNotifier.new);

class DiarySortNotifier extends Notifier<DiarySort> {
  @override
  DiarySort build() => DiarySort.lastWatched;

  void set(DiarySort sort) => state = sort;
}

/// `null` means 全部; otherwise the grid shows that media type only.
final NotifierProvider<DiaryTypeFilterNotifier, MediaType?>
    diaryTypeFilterProvider =
    NotifierProvider<DiaryTypeFilterNotifier, MediaType?>(
        DiaryTypeFilterNotifier.new);

class DiaryTypeFilterNotifier extends Notifier<MediaType?> {
  @override
  MediaType? build() => null;

  void set(MediaType? type) => state = type;
}

final AsyncNotifierProvider<DiaryFilmsNotifier, List<DiaryFilm>>
    diaryFilmsProvider =
    AsyncNotifierProvider<DiaryFilmsNotifier, List<DiaryFilm>>(
        DiaryFilmsNotifier.new);

/// The whole diary plus every write the screens make; each write ends with a
/// reload so the grid, calendar and stats stay in step.
class DiaryFilmsNotifier extends AsyncNotifier<List<DiaryFilm>> {
  DiaryRepository get _repo => ref.read(diaryRepositoryProvider);
  final Map<int, ({Future<void> result, bool forced})> _ratingRequests =
      <int, ({Future<void> result, bool forced})>{};
  int _reloadId = 0;

  @override
  Future<List<DiaryFilm>> build() {
    return ref.watch(diaryRepositoryProvider).loadFilms();
  }

  Future<void> reload() async {
    final int id = ++_reloadId;
    final AsyncValue<List<DiaryFilm>> loaded =
        await AsyncValue.guard<List<DiaryFilm>>(() => _repo.loadFilms());
    if (id == _reloadId) state = loaded;
  }

  Future<void> fillMissingRatings() async {
    final AsyncValue<List<DiaryFilm>> loaded =
        await AsyncValue.guard<List<DiaryFilm>>(() => future);
    for (final DiaryFilm film in loaded.valueOrNull ?? const <DiaryFilm>[]) {
      if (film.hasMissingExternalRating) await refreshRatings(film.itemId);
    }
  }

  Future<void> refreshRatings(int itemId, {bool force = false}) async {
    final ({Future<void> result, bool forced})? pending = _ratingRequests[itemId];
    if (pending != null) {
      await pending.result;
      if (force && !pending.forced) await refreshRatings(itemId, force: true);
      return;
    }
    final Future<void> request = _fetchRatings(itemId, force: force);
    _ratingRequests[itemId] = (result: request, forced: force);
    try {
      await request;
    } finally {
      _ratingRequests.remove(itemId);
    }
  }

  Future<void> _fetchRatings(int itemId, {required bool force}) async {
    final DiaryRepository repo = _repo;
    try {
      final DiaryFilm? film = await repo.loadFilm(itemId);
      if (film == null || (!force && !film.hasMissingExternalRating)) return;
      final DateTime? attemptedAt = film.rating?.attemptedAt;
      if (!force &&
          attemptedAt != null &&
          DateTime.now().isBefore(attemptedAt.add(const Duration(hours: 24)))) {
        return;
      }
      final (TitleRating rating, String? _) =
          await ref.read(diaryRatingServiceProvider).fetch(
                itemId: film.itemId,
                title: film.ratingSearchTitle,
                year: film.year,
                doubanId: film.rating?.doubanId,
                imdbId: film.rating?.imdbId,
                tmdbId: film.tmdbId,
                isTv: film.isTv,
                fetchDouban: force || film.doubanRating == null,
                fetchImdb: force || film.imdbRating == null,
              );
      await repo.saveRating(
        TitleRating(
          itemId: itemId,
          doubanId: rating.doubanId,
          doubanRating: rating.doubanRating,
          imdbId: rating.imdbId,
          imdbRating: rating.imdbRating,
          updatedAt: rating.isEmpty
              ? film.rating?.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)
              : rating.updatedAt,
          attemptedAt: DateTime.now(),
        ),
      );
      if (!rating.isEmpty) {
        await reload();
      }
    } catch (_) {
      // A ratings failure must leave the viewing available offline.
    }
  }

  bool _titlesRefreshed = false;

  /// Only titles cached in Russian need the legacy localization repair.
  Future<void> refreshLocalizedTitles() async {
    if (_titlesRefreshed) return;
    _titlesRefreshed = true;
    final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
    final String profileId = ref.read(currentProfileProvider).id;
    final String marker = 'diary_localized_titles_v1_$profileId';
    if (prefs.getBool(marker) ?? false) return;
    final AsyncValue<List<DiaryFilm>> loaded =
        await AsyncValue.guard<List<DiaryFilm>>(() => future);
    final List<DiaryFilm> films = loaded.valueOrNull ?? const <DiaryFilm>[];
    if (films.isEmpty) return;
    final TmdbApi api = ref.read(tmdbApiProvider);
    if (!api.hasApiKey || api.language.startsWith('ru')) return;
    final RegExp cyrillic = RegExp(r'[\u0400-\u052f]');
    bool changed = false;
    bool retry = false;
    for (final DiaryFilm film in films) {
      if (!cyrillic.hasMatch(film.ratingSearchTitle)) continue;
      final int? tmdbId = film.tmdbId;
      if (tmdbId == null || tmdbId <= 0) continue;
      try {
        if (film.isTv) {
          final TvShow? fresh = await api.getTvShow(tmdbId);
          if (fresh == null) continue;
          await _repo.saveTvShow(fresh);
        } else {
          final Movie? fresh = await api.getMovie(tmdbId);
          if (fresh == null) continue;
          await _repo.saveMovie(fresh);
        }
        changed = true;
      } catch (_) {
        retry = true;
      }
    }
    if (changed) await reload();
    if (!retry) await prefs.setBool(marker, true);
  }

  Future<int> logViewing({
    required int itemId,
    required DateTime watchedOn,
    double? rating,
    String? note,
  }) async {
    final int id = await _repo.logViewing(
      itemId: itemId,
      watchedOn: watchedOn,
      rating: rating,
      note: note,
    );
    await reload();
    unawaited(refreshRatings(itemId));
    return id;
  }

  Future<void> updateViewing(WatchEntry entry) async {
    await _repo.updateViewing(entry);
    await reload();
  }

  Future<void> deleteViewing(int id) async {
    await _repo.deleteViewing(id);
    await reload();
  }

  Future<int> addMovie(
    Movie movie, {
    DateTime? watchedOn,
    double? rating,
    String? note,
  }) async {
    final int id = await _repo.addMovie(
      movie,
      watchedOn: watchedOn,
      rating: rating,
      note: note,
    );
    await reload();
    if (movie.runtime == null) unawaited(_fillMovieDetails(id));
    unawaited(refreshRatings(id));
    return id;
  }

  Future<void> _fillMovieDetails(int itemId) async {
    final DiaryRepository repo = _repo;
    final TmdbApi api = ref.read(tmdbApiProvider);
    if (!api.hasApiKey) return;
    try {
      final DiaryFilm? film = await repo.loadFilm(itemId);
      final int? tmdbId = film?.tmdbId;
      if (tmdbId == null || film?.item.movie?.runtime != null) return;
      final Movie? fresh = await api.getMovie(tmdbId);
      if (fresh == null) return;
      await repo.saveMovie(fresh);
      await reload();
    } catch (_) {
      // Keep the search result metadata when TMDB is unavailable.
    }
  }

  Future<int> addTvShow(
    TvShow show, {
    DateTime? watchedOn,
    double? rating,
    String? note,
  }) async {
    final int id = await _repo.addTvShow(
      show,
      watchedOn: watchedOn,
      rating: rating,
      note: note,
    );
    await reload();
    unawaited(refreshRatings(id));
    return id;
  }

  Future<int> addManualFilm({
    required String title,
    required MediaType mediaType,
    DateTime? watchedOn,
    double? rating,
    String? note,
  }) async {
    final int id = await _repo.addManualFilm(
      title: title,
      mediaType: mediaType,
      watchedOn: watchedOn ?? DateTime.now(),
      rating: rating,
      note: note,
    );
    await reload();
    unawaited(refreshRatings(id));
    return id;
  }

  Future<void> setCover(int itemId, String? url) async {
    await _repo.setCover(itemId, url);
    await reload();
  }

  Future<void> rename(int itemId, String? name) async {
    await _repo.rename(itemId, name);
    await reload();
  }

  Future<void> saveGenres(int itemId, DiaryGenres genres) async {
    await _repo.saveGenres(itemId, genres);
    await reload();
  }

  Future<void> deleteFilm(int itemId) async {
    await _repo.deleteFilm(itemId);
    await reload();
  }
}

/// First day of the month the calendar shows.
final NotifierProvider<CalendarMonthNotifier, DateTime> calendarMonthProvider =
    NotifierProvider<CalendarMonthNotifier, DateTime>(CalendarMonthNotifier.new);

class CalendarMonthNotifier extends Notifier<DateTime> {
  static const int firstYear = 1900;
  static const int lastYear = 9999;

  @override
  DateTime build() {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void shift(int months) {
    jumpTo(DateTime(state.year, state.month + months));
  }

  void jumpTo(DateTime day) {
    if (day.year < firstYear || day.year > lastYear) return;
    state = DateTime(day.year, day.month);
  }
}

/// Every viewing inside [month], re-read whenever the diary changes.
final FutureProviderFamily<List<WatchEntry>, DateTime> monthEntriesProvider =
    FutureProvider.family<List<WatchEntry>, DateTime>(
        (Ref ref, DateTime month) async {
  ref.watch(diaryFilmsProvider);
  final DiaryRepository repo = ref.watch(diaryRepositoryProvider);
  final DateTime from = DateTime(month.year, month.month, 1);
  final DateTime to = DateTime(month.year, month.month + 1, 0);
  return repo.viewingsBetween(from, to);
});

final FutureProviderFamily<List<WatchEntry>, int> yearEntriesProvider =
    FutureProvider.family<List<WatchEntry>, int>((Ref ref, int year) async {
  ref.watch(diaryFilmsProvider);
  final DiaryRepository repo = ref.watch(diaryRepositoryProvider);
  return repo.viewingsBetween(DateTime(year, 1, 1), DateTime(year, 12, 31));
});

/// Only titles that were added as "想看" — present in the diary, never watched.
final Provider<List<DiaryFilm>> wishlistProvider = Provider<List<DiaryFilm>>(
  (Ref ref) {
    final List<DiaryFilm> films =
        ref.watch(diaryFilmsProvider).valueOrNull ?? const <DiaryFilm>[];
    return films.where((DiaryFilm f) => f.watchCount == 0).toList()
      ..sort((DiaryFilm a, DiaryFilm b) => a.title.compareTo(b.title));
  },
);

/// The diary without its wishlist entries — what the home grid shows.
final Provider<List<DiaryFilm>> watchedFilmsProvider =
    Provider<List<DiaryFilm>>((Ref ref) {
  final List<DiaryFilm> films =
      ref.watch(diaryFilmsProvider).valueOrNull ?? const <DiaryFilm>[];
  return films.where((DiaryFilm f) => f.watchCount > 0).toList();
});

/// One title for the detail screen, re-read after every write.
final FutureProviderFamily<DiaryFilm?, int> diaryFilmProvider =
    FutureProvider.family<DiaryFilm?, int>((Ref ref, int itemId) async {
  ref.watch(diaryFilmsProvider);
  return ref.watch(diaryRepositoryProvider).loadFilm(itemId);
});

/// Every viewing of one title, newest first — the 观影历史 list.
final FutureProviderFamily<List<WatchEntry>, int> itemViewingsProvider =
    FutureProvider.family<List<WatchEntry>, int>((Ref ref, int itemId) async {
  ref.watch(diaryFilmsProvider);
  final List<WatchEntry> entries =
      await ref.watch(diaryRepositoryProvider).viewings(itemId);
  return entries
    ..sort((WatchEntry a, WatchEntry b) {
      final int byDate = b.watchedOn.compareTo(a.watchedOn);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
});

typedef DiaryCreditsKey = ({int tmdbId, bool isTv});

final AutoDisposeFutureProvider<Map<DiaryCreditsKey, TmdbCredits>>
diaryCachedCreditsProvider =
    FutureProvider.autoDispose<Map<DiaryCreditsKey, TmdbCredits>>((Ref ref) {
      final String language = ref.watch(
        tmdbApiProvider.select((TmdbApi api) => api.language),
      );
      return ref.watch(diaryRepositoryProvider).loadAllCredits(language);
    });

final Provider<DiaryCreditsLoader> diaryCreditsLoaderProvider =
    Provider<DiaryCreditsLoader>((Ref ref) {
      final DiaryCreditsLoader loader = DiaryCreditsLoader(
        ref.watch(diaryRepositoryProvider),
        ref.watch(tmdbApiProvider),
        () => ref.invalidate(diaryCachedCreditsProvider),
      );
      ref.onDispose(loader.dispose);
      return loader;
    });

final AutoDisposeFutureProviderFamily<TmdbCredits, DiaryCreditsKey>
diaryCreditsProvider = FutureProvider.autoDispose
    .family<TmdbCredits, DiaryCreditsKey>(
      (Ref ref, DiaryCreditsKey key) =>
          ref.watch(diaryCreditsLoaderProvider).load(key),
    );

/// Shares pending credits requests between detail and library backfill.
class DiaryCreditsLoader {
  DiaryCreditsLoader(this._repo, this._api, this._onSaved);

  final DiaryRepository _repo;
  final TmdbApi _api;
  final void Function() _onSaved;
  final Map<DiaryCreditsKey, Future<TmdbCredits>> _pending =
      <DiaryCreditsKey, Future<TmdbCredits>>{};
  final Set<DiaryCreditsKey> _queued = <DiaryCreditsKey>{};
  final Set<DiaryCreditsKey> _attempted = <DiaryCreditsKey>{};
  bool _running = false;
  bool _disposed = false;

  void dispose() => _disposed = true;

  Future<TmdbCredits> load(DiaryCreditsKey key) => _pending.putIfAbsent(
    key,
    () => _load(key).whenComplete(() {
      _pending.remove(key);
    }),
  );

  Future<TmdbCredits> _load(DiaryCreditsKey key) async {
    final String language = _api.language;
    final TmdbCredits? cached = await _repo.loadCredits(
      key.tmdbId,
      key.isTv,
      language,
    );
    if (cached != null) return cached;
    if (_disposed || !_api.hasApiKey) return const TmdbCredits();
    final TmdbCredits? fetched = await _api.getCredits(
      key.tmdbId,
      isTv: key.isTv,
    );
    if (_disposed || fetched == null) return const TmdbCredits();
    await _repo.saveCredits(key.tmdbId, key.isTv, language, fetched);
    if (!_disposed) _onSaved();
    return fetched;
  }

  Future<void> fillMissing(Iterable<DiaryFilm> films) async {
    if (!_api.hasApiKey || _disposed) return;
    for (final DiaryFilm film in films) {
      final int? id = film.tmdbId;
      if (id == null || id <= 0) continue;
      final DiaryCreditsKey key = (tmdbId: id, isTv: film.isTv);
      if (_attempted.add(key)) _queued.add(key);
    }
    if (_running) return;
    _running = true;
    try {
      while (!_disposed && _queued.isNotEmpty) {
        final DiaryCreditsKey key = _queued.first;
        _queued.remove(key);
        try {
          await load(key);
        } catch (_) {
          // A failed credit lookup must leave the diary usable.
        }
      }
    } finally {
      _running = false;
    }
  }
}
