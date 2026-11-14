import 'dart:convert';

import 'package:dio/dio.dart';

import '../api_dio.dart';
import 'external_ratings.dart';

/// 豆瓣对没有 Referer、没有浏览器 UA 的请求直接回 403/418，所以默认头按
/// 豆瓣站配；IMDb 单独再补 Accept-Language（见 [_fetchImdbPage]）。
const String _kDoubanUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/120.0 Safari/537.36';

const String _kDoubanBase = 'https://movie.douban.com';
/// IMDb 网页对脚本请求回 202 + 空包，只有这个 GraphQL 端点还能问出分来。
const String _kImdbGraphql = 'https://api.graphql.imdb.com/';
/// 不带这个头，GraphQL 端点回 403。
const String _kImdbClientName = 'imdb-web-next-localized';

/// 豆瓣详情页一次抓取的产物。
class _DoubanPage {
  const _DoubanPage({this.rating, this.error});

  final double? rating;
  final String? error;
}

/// IMDb 详情页一次抓取的产物。
class _ImdbPage {
  const _ImdbPage({this.rating, this.error});

  final double? rating;
  final String? error;
}

/// 豆瓣 + IMDb 的评分抓取。只用 dio 加正则，不引 html 包。
///
/// 每一步都单独 try/catch：网络错误、非 200、解析失败都不抛异常，原因汇总
/// 进 [ExternalRatings.error]，另一站的结果照常返回。
class ExternalRatingLookup {
  ExternalRatingLookup({Dio? dio}) : _dio = dio ?? _createDio();

  final Dio _dio;

  static Dio _createDio() {
    return createApiDio(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: <String, String>{
        'Referer': '$_kDoubanBase/',
        'User-Agent': _kDoubanUserAgent,
      },
      // 豆瓣和 IMDb 都回 HTML：按字符串读，别让 dio 去做 JSON 嗅探。
      responseType: ResponseType.plain,
    );
  }

  /// 豆瓣搜索联想，供“手动选片”用。失败返回空列表。
  Future<List<DoubanSuggestion>> searchDouban(
    String title, {
    int? year,
    String? type,
  }) async {
    final String query = title.trim();
    if (query.isEmpty) {
      return <DoubanSuggestion>[];
    }
    final String encoded = Uri.encodeQueryComponent(query);
    final String url = '$_kDoubanBase/j/subject_suggest?q=$encoded';
    try {
      final Response<String> res = await _dio.get<String>(url);
      if (res.statusCode != 200) {
        return <DoubanSuggestion>[];
      }
      final Object? decoded = jsonDecode(res.data ?? '');
      if (decoded is! List<dynamic>) {
        return <DoubanSuggestion>[];
      }
      final List<DoubanSuggestion> out = <DoubanSuggestion>[];
      for (final Object? item in decoded) {
        if (item is! Map<String, dynamic>) {
          continue;
        }
        final DoubanSuggestion? one = _parseSuggestion(item);
        if (one != null && _typeMatches(one, type)) {
          out.add(one);
        }
      }
      return out;
    } catch (_) {
      return <DoubanSuggestion>[];
    }
  }

  /// Fetch the selected scores, reusing known site IDs.
  Future<ExternalRatings> fetch({
    required String title,
    int? year,
    String? knownDoubanId,
    String? knownImdbId,
    bool fetchDouban = true,
    bool fetchImdb = true,
  }) async {
    final List<String> errors = <String>[];
    final String? doubanId = fetchDouban
        ? _normalizeDoubanId(knownDoubanId) ??
            await _searchDoubanId(title, year, errors)
        : null;
    final _DoubanPage page = doubanId == null
        ? const _DoubanPage()
        : await _fetchDoubanPage(doubanId);
    final String? pageError = page.error;
    if (pageError != null) {
      errors.add(pageError);
    }
    final String? imdbId = fetchImdb ? _normalizeImdbId(knownImdbId) : null;
    final _ImdbPage imdb = imdbId == null
        ? const _ImdbPage()
        : await _fetchImdbPage(imdbId);
    final String? imdbError = imdb.error;
    if (imdbError != null) {
      errors.add(imdbError);
    }

    final double? doubanRating = page.rating;
    final double? imdbRating = imdb.rating;
    if (doubanId != null && pageError == null && doubanRating == null) {
      errors.add('豆瓣无评分');
    }
    if (imdbId != null && imdbError == null && imdbRating == null) {
      errors.add('IMDb 无评分');
    }

    final String joined = errors.join('；');
    return ExternalRatings(
      doubanId: doubanId,
      doubanRating: doubanRating,
      imdbId: imdbId,
      imdbRating: imdbRating,
      error: joined.isEmpty ? null : joined,
    );
  }

  /// 搜索并挑一条；挑不到就把「豆瓣无条目」记进 [errors]。
  Future<String?> _searchDoubanId(
    String title,
    int? year,
    List<String> errors,
  ) async {
    final List<DoubanSuggestion> found = await searchDouban(
      title,
      year: year,
    );
    if (found.isEmpty) {
      errors.add('豆瓣无条目');
      return null;
    }
    return _pickBest(found, title, year).id;
  }

  /// 豆瓣详情页对没有 cookie 的请求一律 302 到反爬页，评分改走
  /// subject_abstract 这个 JSON 接口（{"subject":{"rate":"8.8"}}）。
  Future<_DoubanPage> _fetchDoubanPage(String id) async {
    final String url = '$_kDoubanBase/j/subject_abstract?subject_id=$id';
    try {
      final Response<String> res = await _dio.get<String>(url);
      final int? status = res.statusCode;
      if (status == 403 || status == 418) {
        return const _DoubanPage(error: '豆瓣拒绝访问');
      }
      if (status == 404) {
        return const _DoubanPage(error: '豆瓣无条目');
      }
      if (status != 200) {
        return const _DoubanPage(error: '豆瓣接口异常');
      }
      final Object? decoded = jsonDecode(res.data ?? '');
      if (decoded is! Map<String, dynamic>) {
        return const _DoubanPage(error: '豆瓣接口异常');
      }
      final Object? subject = decoded['subject'];
      if (subject is! Map<String, dynamic>) {
        return const _DoubanPage(error: '豆瓣无条目');
      }
      return _DoubanPage(rating: _doubanRate(subject));
    } catch (_) {
      return const _DoubanPage(error: '豆瓣请求失败');
    }
  }

  /// subject_abstract 把分数放在 subject.rate；旧接口偶尔给 subject.rating.value。
  static double? _doubanRate(Map<String, dynamic> subject) {
    final double? fromRate = _score(_text(subject['rate']));
    if (fromRate != null) {
      return fromRate;
    }
    final Object? rating = subject['rating'];
    if (rating is Map<String, dynamic>) {
      return _score(_text(rating['value']));
    }
    return null;
  }

  /// IMDb 详情页对脚本请求回 202 + 空包，改走它自己的 GraphQL：
  /// 必须带 x-imdb-client-name，否则 403。
  Future<_ImdbPage> _fetchImdbPage(String imdbId) async {
    const String template = 'query{title(id:"IMDB_ID")'
        '{ratingsSummary{aggregateRating}}}';
    try {
      final Response<String> res = await _dio.post<String>(
        _kImdbGraphql,
        data: jsonEncode(<String, String>{
          'query': template.replaceFirst('IMDB_ID', imdbId),
        }),
        options: Options(
          headers: <String, String>{
            'content-type': 'application/json',
            'x-imdb-client-name': _kImdbClientName,
            'Accept-Language': 'en-US,en;q=0.9',
          },
        ),
      );
      final int? status = res.statusCode;
      if (status == 403 || status == 429) {
        return const _ImdbPage(error: 'IMDb 拒绝访问');
      }
      if (status != 200) {
        return const _ImdbPage(error: 'IMDb 接口异常');
      }
      final Object? decoded = jsonDecode(res.data ?? '');
      if (decoded is! Map<String, dynamic>) {
        return const _ImdbPage(error: 'IMDb 接口异常');
      }
      final Object? data = decoded['data'];
      if (data is! Map<String, dynamic>) {
        return const _ImdbPage(error: 'IMDb 无条目');
      }
      final Object? title = data['title'];
      if (title is! Map<String, dynamic>) {
        return const _ImdbPage(error: 'IMDb 无条目');
      }
      final Object? summary = title['ratingsSummary'];
      if (summary is! Map<String, dynamic>) {
        return const _ImdbPage(error: 'IMDb 无评分');
      }
      return _ImdbPage(rating: _score(_text(summary['aggregateRating'])));
    } catch (_) {
      return const _ImdbPage(error: 'IMDb 请求失败');
    }
  }

  /// JSON 里的 num 和 String 都交给 [_score] 解析。
  static String? _text(Object? raw) {
    if (raw is num) {
      return '$raw';
    }
    if (raw is String) {
      return raw;
    }
    return null;
  }






  /// 十分制；0 视为“未评分”，越界值丢弃。
  static double? _score(String? text) {
    if (text == null) {
      return null;
    }
    final double? value = double.tryParse(text.trim());
    if (value == null || value <= 0 || value > 10) {
      return null;
    }
    return value;
  }

  static DoubanSuggestion? _parseSuggestion(Map<String, dynamic> json) {
    final Object? rawId = json['id'];
    final String id = rawId == null ? '' : '$rawId'.trim();
    if (id.isEmpty) {
      return null;
    }
    final Object? rawTitle = json['title'];
    final String title = rawTitle is String ? rawTitle.trim() : '';
    if (title.isEmpty) {
      return null;
    }
    final Object? rawSub = json['sub_title'];
    final String sub = rawSub is String ? rawSub.trim() : '';
    final Object? rawType = json['type'];
    final String kind = rawType is String ? rawType.trim() : '';
    return DoubanSuggestion(
      id: id,
      title: title,
      subTitle: sub.isEmpty ? null : sub,
      year: _parseYear(json['year']),
      type: kind.isEmpty ? null : kind,
    );
  }

  /// year 可能是 2005、'2005'、'(2005)'、'2005-06-01'，只留数字。
  static int? _parseYear(Object? raw) {
    if (raw == null) {
      return null;
    }
    final String digits = '$raw'.replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) {
      return null;
    }
    final int? year = int.tryParse(digits);
    if (year == null || year < 1870 || year > 2200) {
      return null;
    }
    return year;
  }

  static bool _typeMatches(DoubanSuggestion one, String? type) {
    if (type == null || type.isEmpty) {
      return true;
    }
    return one.type == type;
  }

  static String _normalizeTitle(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  }

  /// 同名同年 > 同名 > 副标题含查询词 > 第一条。
  static DoubanSuggestion _pickBest(
    List<DoubanSuggestion> candidates,
    String title,
    int? year,
  ) {
    final String wanted = _normalizeTitle(title);
    for (final DoubanSuggestion one in candidates) {
      final bool sameTitle = _normalizeTitle(one.title) == wanted;
      if (sameTitle && year != null && one.year == year) {
        return one;
      }
    }
    for (final DoubanSuggestion one in candidates) {
      if (_normalizeTitle(one.title) == wanted) {
        return one;
      }
    }
    if (wanted.isNotEmpty) {
      for (final DoubanSuggestion one in candidates) {
        final String? sub = one.subTitle;
        if (sub != null && _normalizeTitle(sub).contains(wanted)) {
          return one;
        }
      }
    }
    return candidates.first;
  }

  static String? _normalizeDoubanId(String? raw) {
    if (raw == null) {
      return null;
    }
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// 也接受 https://www.imdb.com/title/tt0111161/ 这种整串。
  static String? _normalizeImdbId(String? raw) {
    if (raw == null) {
      return null;
    }
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (RegExp(r'^tt\d+$').hasMatch(trimmed)) {
      return trimmed;
    }
    return RegExp(r'(tt\d{7,8})').firstMatch(trimmed)?.group(1);
  }
}
