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
    mediaListEntry { id status progress score }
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

  Future<List<Anime>> trending({int page = 1, int perPage = 12}) {
    return _mediaList('''
      query (\$page: Int, \$perPage: Int) {
        Page(page: \$page, perPage: \$perPage) {
          media(type: ANIME, isAdult: false, sort: [TRENDING_DESC, POPULARITY_DESC]) { $_mediaFields }
        }
      }
    ''', variables: {'page': page, 'perPage': perPage});
  }

  Future<List<Anime>> popular({int page = 1, int perPage = 12}) {
    return _mediaList('''
      query (\$page: Int, \$perPage: Int) {
        Page(page: \$page, perPage: \$perPage) {
          media(type: ANIME, isAdult: false, sort: [POPULARITY_DESC]) { $_mediaFields }
        }
      }
    ''', variables: {'page': page, 'perPage': perPage});
  }

  Future<List<Anime>> seasonal({required String season, required int year, int page = 1, int perPage = 12}) {
    return _mediaList('''
      query (\$page: Int, \$perPage: Int, \$season: MediaSeason, \$year: Int) {
        Page(page: \$page, perPage: \$perPage) {
          media(type: ANIME, isAdult: false, season: \$season, seasonYear: \$year, sort: [POPULARITY_DESC]) { $_mediaFields }
        }
      }
    ''', variables: {'page': page, 'perPage': perPage, 'season': season, 'year': year});
  }

  Future<List<Anime>> recommended({List<String> genres = const [], String? token}) {
    if (genres.isNotEmpty) {
      return _mediaList('''
        query (\$page: Int, \$perPage: Int, \$genres: [String]) {
          Page(page: \$page, perPage: \$perPage) {
            media(type: ANIME, isAdult: false, genre_in: \$genres, sort: [SCORE_DESC, POPULARITY_DESC]) { $_mediaFields }
          }
        }
      ''', variables: {'page': 1, 'perPage': 12, 'genres': genres.take(3).toList()}, token: token);
    }
    return trending(page: 2, perPage: 12);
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
  }) async {
    final args = StringBuffer('type: ANIME, isAdult: false');
    if (query.trim().isNotEmpty) {
      final safe = query.trim().replaceAll('"', '\\"');
      args.write(', search: "$safe"');
    }
    if (genres.isNotEmpty) {
      args.write(', genre_in: ${jsonEncode(genres)}');
    }
    if (yearRange != null && yearRange.isNotEmpty) {
      args.write(', seasonYear: $yearRange');
    }
    if (format != null && format.isNotEmpty) {
      args.write(', format: $format');
    }
    if (status != null && status.isNotEmpty) {
      args.write(', status: $status');
    }
    if (mode == 'This Season' && season != null && seasonYear != null) {
      args.write(', season: $season, seasonYear: $seasonYear');
    }
    final sortValue = switch (sort) {
      'Score' => 'SCORE_DESC',
      'Newest' => 'START_DATE_DESC',
      'Title' => 'TITLE_ROMAJI',
      'Trending' => 'TRENDING_DESC',
      _ => mode == 'Trending' ? 'TRENDING_DESC' : 'POPULARITY_DESC',
    };
    args.write(', sort: [$sortValue]');

    return _mediaList('''
      query (\$page: Int, \$perPage: Int) {
        Page(page: \$page, perPage: \$perPage) {
          media(${args.toString()}) { $_mediaFields }
        }
      }
    ''', variables: {'page': page, 'perPage': perPage}, token: token);
  }

  Future<AnimeDetails> mediaDetails(int id, {String? token}) async {
    final data = await _post('''
      query (\$id: Int) {
        Media(id: \$id, type: ANIME) {
          $_mediaFields
          relations {
            edges {
              relationType(version: 2)
              node { id title { romaji english native } coverImage { large } format status episodes mediaListEntry { id status progress score } }
            }
          }
          recommendations(perPage: 10, sort: [RATING_DESC]) {
            nodes {
              mediaRecommendation {
                id title { romaji english native } coverImage { extraLarge large } format status episodes seasonYear averageScore genres mediaListEntry { id status progress score }
              }
            }
          }
        }
      }
    ''', variables: {'id': id}, token: token);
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
    final data = await _post('''
      query { Viewer { id name avatar { large medium } } }
    ''', token: token);
    final viewer = data['Viewer'] as Map<String, dynamic>?;
    if (viewer == null) {
      throw const AniListException('Your AniList session is invalid. Reconnect your account in Settings.', statusCode: 401);
    }
    return UserProfile.fromJson(viewer);
  }

  /// Returns all anime list entries for the user, grouped by [ListStatus].
  Future<Map<ListStatus, List<Anime>>> mediaList(int userId, {required String token}) async {
    final data = await _post('''
      query (\$userId: Int) {
        MediaListCollection(userId: \$userId, type: ANIME, forceSingleCompletedList: false) {
          lists {
            entries {
              id
              status
              progress
              score
              updatedAt
              media { $_mediaFields }
            }
          }
        }
      }
    ''', variables: {'userId': userId}, token: token);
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
    int? status,
    int? progress,
    int? score,
    int? entryId,
  }) async {
    final data = await _post('''
      mutation (\$mediaId: Int, \$status: MediaListStatus, \$progress: Int, \$score: Float, \$entryId: Int) {
        SaveMediaListEntry(mediaId: \$mediaId, status: \$status, progress: \$progress, scoreRaw: \$score, id: \$entryId) {
          id status progress score updatedAt
        }
      }
    ''', token: token, variables: {
      'mediaId': mediaId,
      if (status != null) 'status': status,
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
    await _post('''
      mutation (\$id: Int) {
        DeleteMediaListEntry(id: \$id) { deleted }
      }
    ''', token: token, variables: {'id': entryId});
  }
}

/// Converts a numeric status into AniList's MediaListStatus enum integer.
int? statusToApiInt(ListStatus? s) {
  if (s == null) return null;
  return ListStatus.values.indexOf(s) + 1;
}
