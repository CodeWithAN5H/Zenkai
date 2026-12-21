import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';

class AniListException implements Exception {
  final String message;
  final int? statusCode;
  const AniListException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

/// Direct GraphQL client for https://graphql.anilist.co.
class AniListClient {
  static const endpoint = 'https://graphql.anilist.co';
  static const authorizeUrl = 'https://anilist.co/api/v2/oauth/authorize';
  static const pinRedirect = 'https://anilist.co/api/v2/oauth/pin';

  final http.Client _http;
  AniListClient([http.Client? client]) : _http = client ?? http.Client();

  static const _mediaFields = '''
    id
    title { romaji english native }
    coverImage { extraLarge large }
    bannerImage
    format
    episodes
    duration
    averageScore
    meanScore
    status
    season
    seasonYear
    genres
    synonyms
    description(asHtml: false)
    studios(isMain: true) { nodes { name } }
    mediaListEntry { id status progress scoreRaw: score(format: POINT_100) }
    isAdult
  ''';

  Future<Map<String, dynamic>> _post(
    String query, {
    Map<String, dynamic> variables = const {},
    String? token,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    http.Response res;
    try {
      res = await _http
          .post(
            Uri.parse(endpoint),
            headers: headers,
            body: jsonEncode({'query': query, 'variables': variables}),
          )
          .timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw const AniListException('The request to AniList timed out. Check your connection and try again.');
    } catch (_) {
      throw const AniListException('Could not reach AniList. Check your internet connection and try again.');
    }

    if (res.statusCode == 429) {
      final retry = res.headers['retry-after'];
      throw AniListException(
        retry != null
            ? 'AniList rate limit reached. Try again in $retry seconds.'
            : 'AniList rate limit reached. Wait a moment and try again.',
        statusCode: 429,
      );
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw AniListException('AniList returned an unexpected response (${res.statusCode}).', statusCode: res.statusCode);
    }

    final errors = body['errors'];
    if (errors is List && errors.isNotEmpty) {
      final first = errors.first;
      final msg = first is Map ? (first['message']?.toString() ?? 'Unknown AniList error') : 'Unknown AniList error';
      if (res.statusCode == 401 || msg.toLowerCase().contains('invalid token')) {
        throw AniListException('Your AniList session expired. Reconnect your account in Settings.', statusCode: res.statusCode);
      }
      throw AniListException(msg, statusCode: res.statusCode);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AniListException('AniList request failed (HTTP ${res.statusCode}).', statusCode: res.statusCode);
    }
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const AniListException('AniList returned no data.');
    }
    return data;
  }

  Future<List<Anime>> _mediaList(
    String query, {
    Map<String, dynamic> variables = const {},
    String? token,
    String key = 'Page',
  }) async {
    final data = await _post(query, variables: variables, token: token);
    final page = data[key] as Map<String, dynamic>?;
    final media = (page?['media'] as List?) ?? const [];
    return media
        .whereType<Map>()
        .map((e) => Anime.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  // Merges two sorted lists by alternating items, de-duplicating by id.
  List<Anime> _mergeAnime(List<Anime> a, List<Anime> b, int limit) {
    final out = <Anime>[];
    final seen = <int>{};
    var i = 0, j = 0;
    while (out.length < limit && (i < a.length || j < b.length)) {
      if (i < a.length) {
        if (seen.add(a[i].id)) out.add(a[i]);
        i++;
        if (out.length >= limit) break;
      }
      if (j < b.length) {
        if (seen.add(b[j].id)) out.add(b[j]);
        j++;
      }
    }
    return out;
  }

  Future<List<Anime>> trending({int page = 1, int perPage = 12, bool includeAdult = false}) async {
    if (!includeAdult || page != 1) {
      return _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: false, sort: [TRENDING_DESC, POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage});
    }
    final nonAdult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: false, sort: [TRENDING_DESC, POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage});
    final adult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: true, genre_not_in: ["Hentai"], sort: [TRENDING_DESC, POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage});
    return _mergeAnime(nonAdult, adult, perPage);
  }

  Future<List<Anime>> popular({int page = 1, int perPage = 12, bool includeAdult = false}) async {
    if (!includeAdult || page != 1) {
      return _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: false, sort: [POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage});
    }
    final nonAdult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: false, sort: [POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage});
    final adult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: true, genre_not_in: ["Hentai"], sort: [POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage});
    return _mergeAnime(nonAdult, adult, perPage);
  }

  Future<List<Anime>> seasonal({required String season, required int year, int page = 1, int perPage = 12, bool includeAdult = false}) async {
    if (!includeAdult || page != 1) {
      return _mediaList('''\n      query (\$page: Int, \$perPage: Int, \$season: MediaSeason, \$year: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: false, season: \$season, seasonYear: \$year, sort: [POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage, 'season': season, 'year': year});
    }
    final nonAdult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int, \$season: MediaSeason, \$year: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: false, season: \$season, seasonYear: \$year, sort: [POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage, 'season': season, 'year': year});
    final adult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int, \$season: MediaSeason, \$year: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(type: ANIME, isAdult: true, genre_not_in: ["Hentai"], season: \$season, seasonYear: \$year, sort: [POPULARITY_DESC]) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage, 'season': season, 'year': year});
    return _mergeAnime(nonAdult, adult, perPage);
  }

  Future<List<Anime>> recommended({List<String> genres = const [], String? token, bool includeAdult = false}) async {
    if (genres.isNotEmpty) {
      if (!includeAdult) {
        return _mediaList('''\n        query (\$page: Int, \$perPage: Int, \$genres: [String]) {\n          Page(page: \$page, perPage: \$perPage) {\n            media(type: ANIME, isAdult: false, genre_in: \$genres, sort: [SCORE_DESC, POPULARITY_DESC]) { $_mediaFields }\n          }\n        }\n      ''', variables: {'page': 1, 'perPage': 12, 'genres': genres.take(3).toList()}, token: token);
      }
      final nonAdult = await _mediaList('''\n        query (\$page: Int, \$perPage: Int, \$genres: [String]) {\n          Page(page: \$page, perPage: \$perPage) {\n            media(type: ANIME, isAdult: false, genre_in: \$genres, sort: [SCORE_DESC, POPULARITY_DESC]) { $_mediaFields }\n          }\n        }\n      ''', variables: {'page': 1, 'perPage': 12, 'genres': genres.take(3).toList()}, token: token);
      final adult = await _mediaList('''\n        query (\$page: Int, \$perPage: Int, \$genres: [String]) {\n          Page(page: \$page, perPage: \$perPage) {\n            media(type: ANIME, isAdult: true, genre_not_in: ["Hentai"], genre_in: \$genres, sort: [SCORE_DESC, POPULARITY_DESC]) { $_mediaFields }\n          }\n        }\n      ''', variables: {'page': 1, 'perPage': 12, 'genres': genres.take(3).toList()}, token: token);
      return _mergeAnime(nonAdult, adult, 12);
    }
    return trending(page: 2, perPage: 12, includeAdult: includeAdult);
  }

  /// Discover search with filters. [mode] is All, Trending, Popular or This Season.
  Future<List<Anime>> search({
    String query = '',
    List<String> genres = const [],
    String mode = 'All',
    String sort = 'Popularity',
    String? yearRange,
    String? format,
    String? status,
    String? season,
    int? seasonYear,
    int page = 1,
    int perPage = 30,
    String? token,
    bool includeAdult = false,
  }) async {
    String buildArgs({bool? adult}) {
      final b = StringBuffer('type: ANIME');
      if (adult == true) {
        b.write(', isAdult: true, genre_not_in: ["Hentai"]');
      } else {
        b.write(', isAdult: false');
      }
      if (query.trim().isNotEmpty) {
        final safe = query.trim().replaceAll('"', '\\\\"');
        b.write(', search: "$safe"');
      }
      if (genres.isNotEmpty) {
        b.write(', genre_in: ${jsonEncode(genres)}');
      }
      if (yearRange != null && yearRange.isNotEmpty) {
        b.write(', seasonYear: $yearRange');
      }
      if (format != null && format.isNotEmpty) {
        b.write(', format: $format');
      }
      if (status != null && status.isNotEmpty) {
        b.write(', status: $status');
      }
      if (mode == 'This Season' && season != null && seasonYear != null) {
        b.write(', season: $season, seasonYear: $seasonYear');
      }
      final sortValue = switch (sort) {
        'Score' => 'SCORE_DESC',
        'Newest' => 'START_DATE_DESC',
        'Title' => 'TITLE_ROMAJI',
        'Trending' => 'TRENDING_DESC',
        _ => mode == 'Trending' ? 'TRENDING_DESC' : 'POPULARITY_DESC',
      };
      b.write(', sort: [$sortValue]');
      return b.toString();
    }

    if (!includeAdult || page != 1) {
      final args = buildArgs(adult: false);
      return _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(${args}) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage}, token: token);
    }
    final nonAdult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(${buildArgs(adult: false)}) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage}, token: token);
    final adult = await _mediaList('''\n      query (\$page: Int, \$perPage: Int) {\n        Page(page: \$page, perPage: \$perPage) {\n          media(${buildArgs(adult: true)}) { $_mediaFields }\n        }\n      }\n    ''', variables: {'page': page, 'perPage': perPage}, token: token);
    return _mergeAnime(nonAdult, adult, perPage);
  }

  Future<AnimeDetails> mediaDetails(int id, {String? token}) async {
    final data = await _post('''\n      query (\$id: Int) {\n        Media(id: \$id, type: ANIME) {\n          $_mediaFields\n          relations {\n            edges {\n              relationType(version: 2)\n              node { id title { romaji english native } coverImage { large } format status episodes mediaListEntry { id status progress scoreRaw: score(format: POINT_100) } }\n            }\n          }\n          recommendations(perPage: 10, sort: [RATING_DESC]) {\n            nodes {\n              mediaRecommendation {\n                id title { romaji english native } coverImage { extraLarge large } format status episodes seasonYear averageScore genres mediaListEntry { id status progress scoreRaw: score(format: POINT_100) }\n              }\n            }\n          }\n        }\n      }\n    ''', variables: {'id': id}, token: token);
    final media = data['Media'] as Map<String, dynamic>?;
    if (media == null) {
      throw const AniListException('This anime was not found on AniList.');
    }
    final anime = Anime.fromJson(media);
    final relations = <RelatedAnime>[];
    final relEdges = ((media['relations'] as Map?)?['edges'] as List?) ?? const [];
    for (final edge in relEdges.whereType<Map>()) {
      final node = edge['node'];
      if (node is Map) {
        relations.add(RelatedAnime(
          (edge['relationType']?.toString() ?? 'RELATED').replaceAll('_', ' '),
          Anime.fromJson(Map<String, dynamic>.from(node)),
        ));
      }
    }
    final recs = <Anime>[];
    final recNodes = ((media['recommendations'] as Map?)?['nodes'] as List?) ?? const [];
    for (final node in recNodes.whereType<Map>()) {
      final m = node['mediaRecommendation'];
      if (m is Map) {
        recs.add(Anime.fromJson(Map<String, dynamic>.from(m)));
      }
    }
    return AnimeDetails(anime: anime, relations: relations, recommendations: recs);
  }

  Future<UserProfile> viewer(String token) async {
    final data = await _post('''\n      query { Viewer { id name avatar { large medium } } }\n    ''', token: token);
    final viewer = data['Viewer'] as Map<String, dynamic>?;
    if (viewer == null) {
      throw const AniListException('Your AniList session is invalid. Reconnect your account in Settings.', statusCode: 401);
    }
    return UserProfile.fromJson(viewer);
  }

  /// Returns all anime list entries for the user, grouped by [ListStatus].
  Future<Map<ListStatus, List<Anime>>> mediaList(int userId, {required String token}) async {
    final data = await _post('''\n      query (\$userId: Int) {\n        MediaListCollection(userId: \$userId, type: ANIME, forceSingleCompletedList: false) {\n          lists {\n            entries {\n              id\n              status\n              progress\n              scoreRaw: score(format: POINT_100)\n              updatedAt\n              media { $_mediaFields }\n            }\n          }\n        }\n      }\n    ''', variables: {'userId': userId}, token: token);
    final collection = data['MediaListCollection'] as Map<String, dynamic>?;
    final lists = (collection?['lists'] as List?) ?? const [];
    final result = <ListStatus, List<Anime>>{};
    for (final list in lists.whereType<Map>()) {
      final entries = (list['entries'] as List?) ?? const [];
      for (final entry in entries.whereType<Map>()) {
        final e = Map<String, dynamic>.from(entry);
        final media = e['media'];
        if (media is! Map) continue;
        final listEntry = ListEntry.fromJson(e);
        final anime = Anime.fromJson(
          Map<String, dynamic>.from(media)..['mediaListEntry'] = null,
          listEntry: listEntry,
        );
        result.putIfAbsent(listEntry.status, () => []).add(anime);
      }
    }
    for (final list in result.values) {
      list.sort((a, b) => (b.listEntry?.updatedAt ?? 0).compareTo(a.listEntry?.updatedAt ?? 0));
    }
    return result;
  }

  /// Create or update a list entry. Returns the saved entry from AniList.
  Future<ListEntry> saveEntry(
    String token, {
    required int mediaId,
    ListStatus? status,
    int? progress,
    int? score,
    int? entryId,
  }) async {
    final data = await _post('''\n      mutation (\$mediaId: Int, \$status: MediaListStatus, \$progress: Int, \$score: Int, \$entryId: Int) {\n        SaveMediaListEntry(mediaId: \$mediaId, status: \$status, progress: \$progress, scoreRaw: \$score, id: \$entryId) {\n          id status progress scoreRaw: score(format: POINT_100) updatedAt\n        }\n      }\n    ''', token: token, variables: {
      'mediaId': mediaId,
      if (status != null) 'status': status.apiValue,
      if (progress != null) 'progress': progress,
      if (score != null) 'score': score,
      if (entryId != null) 'entryId': entryId,
    });
    final entry = data['SaveMediaListEntry'];
    if (entry is! Map) {
      throw const AniListException('AniList did not confirm the list update.');
    }
    return ListEntry.fromJson(Map<String, dynamic>.from(entry));
  }

  Future<void> deleteEntry(String token, int entryId) async {
    await _post('''\n      mutation (\$id: Int) {\n        DeleteMediaListEntry(id: \$id) { deleted }\n      }\n    ''', token: token, variables: {'id': entryId});
  }
}
