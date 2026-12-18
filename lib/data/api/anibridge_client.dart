import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';

class AniBridgeException implements Exception {
  final String message;
  const AniBridgeException(this.message);
  @override
  String toString() => message;
}

/// Client for the AniBridge streaming backend.
///
/// Verified contract (Anivexa API 2.3):
///   GET /                                  → { providers: [...], routes: [...] }
///   GET /episodes/:provider/:anilistId     → { [provider]: { meta, episodes: { sub: [...], dub: [...] } } }
///   GET /watch/:provider/:id/:audio/...    → { episode, audio, streams: [ { url, type, server, referer, subtitles, priority, isActive, subtitleType, intro, outro } ] }
class AniBridgeClient {
  static const defaultBaseUrl = 'https://anibridge.anshsingh411k.workers.dev';
  /// Providers ordered by playback reliability. Providers whose streams use
  /// standard HLS (with Referer headers) come first; `reanime` serves
  /// encrypted playlists, so it is used only as a last resort.
  static const _preferredOrder = [
    'anikoto',
    'animegg',
    'anizone',
    'pahenime',
    'animesalt',
    'kaa',
    'animedunya',
    'animeonsen',
    'anipm',
    'animeheaven',
    'mmani',
    'animenosub',
    'anihq',
    'reanime',
  ];
  static const _fallbackProviders = _preferredOrder;

  int _providerRank(String provider) {
    final i = _preferredOrder.indexOf(provider);
    return i < 0 ? 999 : i;
  }

  final http.Client _http;
  String baseUrl;
  List<String>? _providers;

  AniBridgeClient({this.baseUrl = defaultBaseUrl, http.Client? client})
      : _http = client ?? http.Client();

  String _cleanBase() {
    var b = baseUrl.trim();
    while (b.endsWith('/')) {
      b = b.substring(0, b.length - 1);
    }
    return b;
  }

  Uri _uri(String path) => Uri.parse('${_cleanBase()}$path');

  Future<String> _getBody(String path, {Duration timeout = const Duration(seconds: 30)}) async {
    if (!_cleanBase().startsWith('http')) {
      throw const AniBridgeException('The AniBridge endpoint in Settings is not a valid URL.');
    }
    http.Response res;
    try {
      res = await _http.get(_uri(path), headers: const {'Accept': 'application/json'}).timeout(timeout);
    } on TimeoutException {
      throw const AniBridgeException('AniBridge took too long to respond.');
    } catch (_) {
      throw const AniBridgeException('Could not reach AniBridge. Check your connection or endpoint.');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AniBridgeException('AniBridge request failed (HTTP ${res.statusCode}).');
    }
    return res.body;
  }

  /// Reads provider order from the backend root. Falls back to a known list.
  Future<List<String>> providers() async {
    if (_providers != null) return _providers!;
    try {
      final body = await _getBody('/', timeout: const Duration(seconds: 12));
      final json = jsonDecode(body) as Map<String, dynamic>;
      final list = (json['providers'] as List?)?.map((e) => e.toString()).toList();
      if (list != null && list.isNotEmpty) {
        list.sort((a, b) => _providerRank(a).compareTo(_providerRank(b)));
        _providers = list;
        return list;
      }
    } catch (_) {
      // Fall through to fallback list.
    }
    return _fallbackProviders;
  }

  /// Tests connectivity to the configured endpoint. Returns latency in ms.
  Future<int> testConnection() async {
    final sw = Stopwatch()..start();
    final body = await _getBody('/', timeout: const Duration(seconds: 12));
    jsonDecode(body);
    sw.stop();
    return sw.elapsedMilliseconds;
  }

  /// Fetches the episode list for an anime.
  ///
  /// Providers are queried in small parallel batches (preferring the backend's
  /// own provider order). The first provider that returns episodes wins.
  Future<EpisodeCatalog?> fetchEpisodes(
    int anilistId, {
    Set<String> skipProviders = const {},
    void Function(String provider, String status)? onProgress,
  }) async {
    final all = (await providers()).where((p) => !skipProviders.contains(p)).toList();
    const batchSize = 4;
    for (var i = 0; i < all.length; i += batchSize) {
      final batch = all.sublist(i, i + batchSize > all.length ? all.length : i + batchSize);
      final futures = <Future<EpisodeCatalog?>>[];
      for (final provider in batch) {
        onProgress?.call(provider, 'trying');
        futures.add(() async {
          try {
            final body = await _getBody('/episodes/$provider/$anilistId?map=true',
                timeout: const Duration(seconds: 30));
            final catalog = parseProviderEpisodes(body, provider);
            if (catalog != null && !catalog.isEmpty) {
              onProgress?.call(provider, 'matched');
              return catalog;
            }
            onProgress?.call(provider, 'empty');
          } catch (_) {
            onProgress?.call(provider, 'failed');
          }
          return null;
        }());
      }
      final results = await Future.wait(futures);
      for (final r in results) {
        if (r != null && !r.isEmpty) return r;
      }
    }
    return null;
  }

  /// Parses a single-provider /episodes response.
  EpisodeCatalog? parseProviderEpisodes(String body, String provider) {
    dynamic json;
    try {
      json = jsonDecode(body);
    } catch (_) {
      return null;
    }
    if (json is! Map) return null;
    final section = json[provider];
    if (section is! Map) return null;
    if (section['error'] != null) return null;
    final eps = section['episodes'];
    if (eps is! Map) return null;

    List<EpisodeInfo> parseAudio(String audio) {
      final raw = eps[audio];
      if (raw is! List) return const [];
      final out = <EpisodeInfo>[];
      for (final e in raw.whereType<Map>()) {
        final m = Map<String, dynamic>.from(e);
        final info = EpisodeInfo.fromJson(m, provider, audio);
        if (info.routeId.isNotEmpty) out.add(info);
      }
      return out;
    }

    final sub = parseAudio('sub');
    final dub = parseAudio('dub');
    if (sub.isEmpty && dub.isEmpty) return null;
    return EpisodeCatalog(provider: provider, sub: sub, dub: dub);
  }

  /// Fetches playable streams for an episode.
  Future<StreamResult> fetchStreams(EpisodeInfo episode) async {
    final route = episode.routeId.startsWith('/') ? episode.routeId.substring(1) : episode.routeId;
    final body = await _getBody('/$route', timeout: const Duration(seconds: 35));
    dynamic json;
    try {
      json = jsonDecode(body);
    } catch (_) {
      throw const AniBridgeException('AniBridge returned malformed stream data.');
    }
    if (json is! Map) {
      throw const AniBridgeException('AniBridge returned an unexpected stream response.');
    }
    final audio = json['audio']?.toString() ?? episode.audio;
    final raw = (json['streams'] as List?) ?? const [];
    final headers = <String, String>{};
    final rawHeaders = json['headers'];
    if (rawHeaders is Map) {
      for (final e in rawHeaders.entries) {
        final v = e.value?.toString() ?? '';
        if (v.isNotEmpty) headers[e.key.toString()] = v;
      }
    }
    final topSubtitles = json['subtitles'];
    final sources = raw.whereType<Map>().map((e) {
      final m = Map<String, dynamic>.from(e);
      final hasSubs = m['subtitles'] is List && (m['subtitles'] as List).isNotEmpty;
      if (!hasSubs && topSubtitles is List) m['subtitles'] = topSubtitles;
      if (m['referer'] == null || (m['referer']?.toString().isEmpty ?? true)) {
        m['referer'] = headers['Referer'];
      }
      return StreamSource.fromJson(m, audio);
    }).where((s) => s.url.startsWith('http')).toList();
    sources.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.priority.compareTo(a.priority);
    });
    return StreamResult(sources: sources, audio: audio, headers: headers);
  }
}
