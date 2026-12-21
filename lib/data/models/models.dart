/// Data models shared across AniList, AniBridge, and local storage.

String? _nonEmpty(String? s) => (s == null || s.trim().isEmpty) ? null : s;

int? _asInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double? _asDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

/// List status used in AniList.
enum ListStatus {
  current('CURRENT', 'Watching'),
  planning('PLANNING', 'Planning'),
  completed('COMPLETED', 'Completed'),
  repeating('REPEATING', 'Rewatching'),
  paused('PAUSED', 'Paused'),
  dropped('DROPPED', 'Dropped');

  final String apiValue;
  final String label;
  const ListStatus(this.apiValue, this.label);

  static ListStatus? fromApi(String? v) {
    if (v == null) return null;
    for (final s in values) {
      if (s.apiValue == v) return s;
    }
    return null;
  }

  static ListStatus fromLabel(String label) {
    for (final s in values) {
      if (s.label == label) return s;
    }
    return ListStatus.current;
  }
}

class ListEntry {
  final int id;
  final ListStatus status;
  final int progress;
  final int? score;
  final int? updatedAt;

  const ListEntry({
    required this.id,
    required this.status,
    required this.progress,
    this.score,
    this.updatedAt,
  });

  factory ListEntry.fromJson(Map<String, dynamic> j) => ListEntry(
        id: _asInt(j['id']) ?? 0,
        status: ListStatus.fromApi(j['status'] as String?) ?? ListStatus.current,
        progress: _asInt(j['progress']) ?? 0,
        score: _asDouble(j['scoreRaw'] ?? j['score'])?.round(),
        updatedAt: _asInt(j['updatedAt']),
      );

  ListEntry copyWith({ListStatus? status, int? progress, int? score}) => ListEntry(
        id: id,
        status: status ?? this.status,
        progress: progress ?? this.progress,
        score: score ?? this.score,
        updatedAt: updatedAt,
      );
}

/// Anime summary used for cards, shelves and grids.
class Anime {
  final int id;
  final String title;
  final String? romaji;
  final String? nativeTitle;
  final String? coverUrl;
  final String? bannerUrl;
  final String? format;
  final String? status; // RELEASING, FINISHED, NOT_YET_RELEASED, ...
  final int? episodes;
  final int? duration;
  final double? score;
  final int? seasonYear;
  final String? season;
  final List<String> genres;
  final String? studio;
  final String? description;
  final List<String> synonyms;
  final ListEntry? listEntry;
  final bool isAdult;

  const Anime({
    required this.id,
    required this.title,
    this.romaji,
    this.nativeTitle,
    this.coverUrl,
    this.bannerUrl,
    this.format,
    this.status,
    this.episodes,
    this.duration,
    this.score,
    this.seasonYear,
    this.season,
    this.genres = const [],
    this.studio,
    this.description,
    this.synonyms = const [],
    this.listEntry,
    this.isAdult = false,
  });

  factory Anime.fromJson(Map<String, dynamic> j, {ListEntry? listEntry}) {
    final title = j['title'] as Map<String, dynamic>? ?? const {};
    final cover = j['coverImage'] as Map<String, dynamic>? ?? const {};
    final studios = j['studios'] as Map<String, dynamic>? ?? const {};
    final nodes = (studios['nodes'] as List?) ?? const [];
    final studioName = nodes.isNotEmpty
        ? _nonEmpty((nodes.first as Map)['name'] as String?)
        : null;
    return Anime(
      id: _asInt(j['id']) ?? 0,
      title: _nonEmpty(title['english'] as String?) ??
          _nonEmpty(title['romaji'] as String?) ??
          _nonEmpty(title['native'] as String?) ??
          'Untitled',
      romaji: _nonEmpty(title['romaji'] as String?),
      nativeTitle: _nonEmpty(title['native'] as String?),
      coverUrl: _nonEmpty((cover['extraLarge'] ?? cover['large']) as String?),
      bannerUrl: _nonEmpty(j['bannerImage'] as String?),
      format: _nonEmpty(j['format'] as String?),
      status: _nonEmpty(j['status'] as String?),
      episodes: _asInt(j['episodes']),
      duration: _asInt(j['duration']),
      score: _asDouble(j['averageScore'] != null ? (_asDouble(j['averageScore'])! / 10) : j['meanScore'] != null ? (_asDouble(j['meanScore'])! / 10) : null),
      seasonYear: _asInt(j['seasonYear']),
      season: _nonEmpty(j['season'] as String?),
      genres: ((j['genres'] as List?) ?? const []).map((e) => e.toString()).toList(),
      studio: studioName,
      description: _cleanDescription(j['description'] as String?),
      synonyms: ((j['synonyms'] as List?) ?? const []).map((e) => e.toString()).toList(),
      listEntry: listEntry ?? (j['mediaListEntry'] != null
          ? ListEntry.fromJson(j['mediaListEntry'] as Map<String, dynamic>)
          : null),
      isAdult: j['isAdult'] == true,
    );
  }

  bool get isAiring => status == 'RELEASING';

  String get statusLabel {
    switch (status) {
      case 'RELEASING':
        return 'Airing';
      case 'FINISHED':
        return 'Finished';
      case 'NOT_YET_RELEASED':
        return 'Upcoming';
      case 'CANCELLED':
        return 'Cancelled';
      case 'HIATUS':
        return 'Hiatus';
      default:
        return status ?? 'Unknown';
    }
  }

  String get formatLabel {
    final f = format ?? 'TV';
    switch (f) {
      case 'TV_SHORT':
        return 'TV Short';
      case 'TV':
        return 'TV';
      case 'MOVIE':
        return 'Movie';
      case 'OVA':
        return 'OVA';
      case 'ONA':
        return 'ONA';
      case 'SPECIAL':
        return 'Special';
      case 'MUSIC':
        return 'Music';
      default:
        return f;
    }
  }

  String get seasonLabel {
    if (season == null || seasonYear == null) return '';
    final s = switch (season!) {
      'WINTER' => 'Winter',
      'SPRING' => 'Spring',
      'SUMMER' => 'Summer',
      'FALL' => 'Fall',
      _ => season!,
    };
    return '$s $seasonYear';
  }

  String? get scoreLabel => score != null ? score!.toStringAsFixed(1) : null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': {'romaji': romaji, 'english': title, 'native': nativeTitle},
        'coverImage': {'extraLarge': coverUrl, 'large': coverUrl},
        'bannerImage': bannerUrl,
        'format': format,
        'episodes': episodes,
        'duration': duration,
        'averageScore': score != null ? (score! * 10).round() : null,
        'status': status,
        'season': season,
        'seasonYear': seasonYear,
        'genres': genres,
        'synonyms': synonyms,
        'description': description,
        'studios': {
          'nodes': [
            {'name': studio}
          ]
        },
      };

  Anime copyWith({ListEntry? listEntry, bool clearEntry = false}) => Anime(
        id: id,
        title: title,
        romaji: romaji,
        nativeTitle: nativeTitle,
        coverUrl: coverUrl,
        bannerUrl: bannerUrl,
        format: format,
        status: status,
        episodes: episodes,
        duration: duration,
        score: score,
        seasonYear: seasonYear,
        season: season,
        genres: genres,
        studio: studio,
        description: description,
        synonyms: synonyms,
        listEntry: clearEntry ? null : (listEntry ?? this.listEntry),
      );
}

String? _cleanDescription(String? html) {
  if (html == null) return null;
  final text = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&mdash;', '—')
      .replaceAll('&ndash;', '–')
      .trim();
  return text.isEmpty ? null : text;
}

class RelatedAnime {
  final String relationType;
  final Anime anime;
  const RelatedAnime(this.relationType, this.anime);
}

class AnimeDetails {
  final Anime anime;
  final List<RelatedAnime> relations;
  final List<Anime> recommendations;

  const AnimeDetails({
    required this.anime,
    this.relations = const [],
    this.recommendations = const [],
  });
}

/// A user profile from AniList.
class UserProfile {
  final int id;
  final String name;
  final String? avatarUrl;
  const UserProfile({required this.id, required this.name, this.avatarUrl});

  factory UserProfile.fromJson(Map<String, dynamic> j) {
    final avatar = j['avatar'] as Map<String, dynamic>? ?? const {};
    return UserProfile(
      id: _asInt(j['id']) ?? 0,
      name: (j['name'] as String?) ?? 'AniList User',
      avatarUrl: _nonEmpty((avatar['large'] ?? avatar['medium']) as String?),
    );
  }
}

/// An AniBridge episode entry.
class EpisodeInfo {
  final String provider;
  final int number;
  final String audio; // sub / dub
  final String title;
  final String? description;
  final String? image;
  final int? durationSeconds;
  final String? airDate;
  /// Route path such as `watch/anikoto/21/sub/anikoto-1`.
  final String routeId;

  const EpisodeInfo({
    required this.provider,
    required this.number,
    required this.audio,
    required this.title,
    this.description,
    this.image,
    this.durationSeconds,
    this.airDate,
    required this.routeId,
  });

  String get key => '$provider-$audio-$number';

  factory EpisodeInfo.fromJson(Map<String, dynamic> j, String provider, String audio) {
    final id = j['id']?.toString() ?? '';
    return EpisodeInfo(
      provider: provider,
      number: _asInt(j['number']) ?? 1,
      audio: audio,
      title: _nonEmpty(j['title'] as String?) ?? 'Episode ${_asInt(j['number']) ?? 1}',
      description: _nonEmpty(j['description'] as String?),
      image: _nonEmpty(j['image'] as String?),
      durationSeconds: _asInt(j['duration']),
      airDate: _nonEmpty(j['airDate'] as String?),
      routeId: id,
    );
  }
}

/// Episodes found for an anime on one AniBridge provider.
class EpisodeCatalog {
  final String provider;
  final List<EpisodeInfo> sub;
  final List<EpisodeInfo> dub;

  const EpisodeCatalog({required this.provider, required this.sub, this.dub = const []});

  bool get isEmpty => sub.isEmpty && dub.isEmpty;
}

class SubtitleTrackInfo {
  final String url;
  final String label;
  final String? language;
  final bool isDefault;
  const SubtitleTrackInfo({
    required this.url,
    required this.label,
    this.language,
    this.isDefault = false,
  });

  factory SubtitleTrackInfo.fromJson(Map<String, dynamic> j) => SubtitleTrackInfo(
        url: j['url']?.toString() ?? '',
        label: _nonEmpty(j['label'] as String?) ?? 'Subtitles',
        language: _nonEmpty(j['srclang'] as String?),
        isDefault: j['default'] == true,
      );
}

class SkipRange {
  final int startSeconds;
  final int endSeconds;
  const SkipRange(this.startSeconds, this.endSeconds);
}

/// One playable stream returned by AniBridge.
class StreamSource {
  final String url;
  final String type;
  final String server;
  final String? embedUrl;
  final String? referer;
  final List<SubtitleTrackInfo> subtitles;
  final int priority;
  final bool isActive;
  final String? subtitleType; // softsub / hardsub
  final SkipRange? intro;
  final SkipRange? outro;
  final String audio;

  const StreamSource({
    required this.url,
    required this.type,
    required this.server,
    this.embedUrl,
    this.referer,
    this.subtitles = const [],
    this.priority = 0,
    this.isActive = false,
    this.subtitleType,
    this.intro,
    this.outro,
    required this.audio,
  });

  bool get isHls => type.toLowerCase().contains('hls') ||
      url.toLowerCase().contains('.m3u8');

  String get qualityLabel {
    final u = url.toLowerCase();
    if (u.contains('1080')) return '1080p';
    if (u.contains('720')) return '720p';
    if (u.contains('480')) return '480p';
    if (u.contains('360')) return '360p';
    return isHls ? 'HLS' : type.toUpperCase();
  }

  factory StreamSource.fromJson(Map<String, dynamic> j, String audio) {
    SkipRange? range(dynamic v) {
      if (v is Map) {
        final s = _asInt(v['start']);
        final e = _asInt(v['end']);
        if (s != null && e != null && e > s) return SkipRange(s, e);
      }
      return null;
    }

    return StreamSource(
      url: j['url']?.toString() ?? '',
      type: j['type']?.toString() ?? 'hls',
      server: _nonEmpty(j['server'] as String?) ?? 'Server',
      embedUrl: _nonEmpty(j['embedUrl'] as String?),
      referer: _nonEmpty(j['referer'] as String?),
      subtitles: ((j['subtitles'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => SubtitleTrackInfo.fromJson(Map<String, dynamic>.from(e)))
          .where((s) => s.url.startsWith('http'))
          .toList(),
      priority: _asInt(j['priority']) ?? 0,
      isActive: j['isActive'] == true,
      subtitleType: _nonEmpty(j['subtitleType'] as String?),
      intro: range(j['intro']),
      outro: range(j['outro']),
      audio: audio,
    );
  }
}

class StreamResult {
  final List<StreamSource> sources;
  final String audio;

  /// Request headers the backend requires when fetching the stream playlists
  /// and segments (for example `Referer` and `User-Agent`).
  final Map<String, String> headers;
  const StreamResult({required this.sources, required this.audio, this.headers = const {}});
}

/// Locally persisted playback progress for one anime.
class WatchProgress {
  final int animeId;
  final String title;
  final String? coverUrl;
  final String? bannerUrl;
  final int episode;
  final String episodeTitle;
  final int positionMs;
  final int durationMs;
  final int? totalEpisodes;
  final String provider;
  final String audio;
  final int updatedAt;

  const WatchProgress({
    required this.animeId,
    required this.title,
    this.coverUrl,
    this.bannerUrl,
    required this.episode,
    required this.episodeTitle,
    required this.positionMs,
    required this.durationMs,
    this.totalEpisodes,
    this.provider = '',
    this.audio = 'sub',
    required this.updatedAt,
  });

  double get fraction =>
      durationMs <= 0 ? 0 : (positionMs / durationMs).clamp(0.0, 1.0);

  bool get isFinished => durationMs > 0 && fraction >= 0.92;

  int get remainingMs => (durationMs - positionMs).clamp(0, durationMs);

  Map<String, dynamic> toJson() => {
        'animeId': animeId,
        'title': title,
        'coverUrl': coverUrl,
        'bannerUrl': bannerUrl,
        'episode': episode,
        'episodeTitle': episodeTitle,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'totalEpisodes': totalEpisodes,
        'provider': provider,
        'audio': audio,
        'updatedAt': updatedAt,
      };

  factory WatchProgress.fromJson(Map<String, dynamic> j) => WatchProgress(
        animeId: _asInt(j['animeId']) ?? 0,
        title: j['title']?.toString() ?? 'Untitled',
        coverUrl: _nonEmpty(j['coverUrl'] as String?),
        bannerUrl: _nonEmpty(j['bannerUrl'] as String?),
        episode: _asInt(j['episode']) ?? 1,
        episodeTitle: j['episodeTitle']?.toString() ?? 'Episode 1',
        positionMs: _asInt(j['positionMs']) ?? 0,
        durationMs: _asInt(j['durationMs']) ?? 0,
        totalEpisodes: _asInt(j['totalEpisodes']),
        provider: j['provider']?.toString() ?? '',
        audio: j['audio']?.toString() ?? 'sub',
        updatedAt: _asInt(j['updatedAt']) ?? 0,
      );

  WatchProgress copyWith({int? positionMs, int? durationMs, int? episode, String? episodeTitle, int? updatedAt}) =>
      WatchProgress(
        animeId: animeId,
        title: title,
        coverUrl: coverUrl,
        bannerUrl: bannerUrl,
        episode: episode ?? this.episode,
        episodeTitle: episodeTitle ?? this.episodeTitle,
        positionMs: positionMs ?? this.positionMs,
        durationMs: durationMs ?? this.durationMs,
        totalEpisodes: totalEpisodes,
        provider: provider,
        audio: audio,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// App settings persisted locally.
class AppSettings {
  final bool oledBlack;
  final bool compactDensity;
  final bool reducedMotion;
  final String defaultQuality; // Auto, 1080p, 720p, 480p
  final bool autoPlayNext;
  final bool skipIntroPrompt;
  final bool hardwareDecoding;
  final String preferredSubtitle; // English, Japanese, Off
  final String subtitleSize; // Small, Medium, Large
  final String subtitleBackground; // None, Scrim, Solid
  final String anibridgeEndpoint;
  final String defaultStartupScreen;
  final bool autoCheckUpdates;
  final String anilistClientId;
  final bool autoSyncProgress;
  final bool showAdultContent;

  const AppSettings({
    this.oledBlack = false,
    this.compactDensity = false,
    this.reducedMotion = false,
    this.defaultQuality = '1080p',
    this.autoPlayNext = true,
    this.skipIntroPrompt = true,
    this.hardwareDecoding = true,
    this.preferredSubtitle = 'English',
    this.subtitleSize = 'Medium',
    this.subtitleBackground = 'Scrim',
    this.anibridgeEndpoint = 'https://anibridge.anshsingh411k.workers.dev',
    this.defaultStartupScreen = 'Home',
    this.autoCheckUpdates = true,
    this.anilistClientId = '',
    this.autoSyncProgress = true,
    this.showAdultContent = false,
  });

  AppSettings copyWith({
    bool? oledBlack,
    bool? compactDensity,
    bool? reducedMotion,
    String? defaultQuality,
    bool? autoPlayNext,
    bool? skipIntroPrompt,
    bool? hardwareDecoding,
    String? preferredSubtitle,
    String? subtitleSize,
    String? subtitleBackground,
    String? anibridgeEndpoint,
    String? defaultStartupScreen,
    bool? autoCheckUpdates,
    String? anilistClientId,
    bool? autoSyncProgress,
    bool? showAdultContent,
  }) {
    return AppSettings(
      oledBlack: oledBlack ?? this.oledBlack,
      compactDensity: compactDensity ?? this.compactDensity,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      defaultQuality: defaultQuality ?? this.defaultQuality,
      autoPlayNext: autoPlayNext ?? this.autoPlayNext,
      skipIntroPrompt: skipIntroPrompt ?? this.skipIntroPrompt,
      hardwareDecoding: hardwareDecoding ?? this.hardwareDecoding,
      preferredSubtitle: preferredSubtitle ?? this.preferredSubtitle,
      subtitleSize: subtitleSize ?? this.subtitleSize,
      subtitleBackground: subtitleBackground ?? this.subtitleBackground,
      anibridgeEndpoint: anibridgeEndpoint ?? this.anibridgeEndpoint,
      defaultStartupScreen: defaultStartupScreen ?? this.defaultStartupScreen,
      autoCheckUpdates: autoCheckUpdates ?? this.autoCheckUpdates,
      anilistClientId: anilistClientId ?? this.anilistClientId,
      autoSyncProgress: autoSyncProgress ?? this.autoSyncProgress,
      showAdultContent: showAdultContent ?? this.showAdultContent,
    );
  }

  Map<String, dynamic> toJson() => {
        'oledBlack': oledBlack,
        'compactDensity': compactDensity,
        'reducedMotion': reducedMotion,
        'defaultQuality': defaultQuality,
        'autoPlayNext': autoPlayNext,
        'skipIntroPrompt': skipIntroPrompt,
        'hardwareDecoding': hardwareDecoding,
        'preferredSubtitle': preferredSubtitle,
        'subtitleSize': subtitleSize,
        'subtitleBackground': subtitleBackground,
        'anibridgeEndpoint': anibridgeEndpoint,
        'defaultStartupScreen': defaultStartupScreen,
        'autoCheckUpdates': autoCheckUpdates,
        'anilistClientId': anilistClientId,
        'autoSyncProgress': autoSyncProgress,
        'showAdultContent': showAdultContent,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    return AppSettings(
      oledBlack: j['oledBlack'] as bool? ?? d.oledBlack,
      compactDensity: j['compactDensity'] as bool? ?? d.compactDensity,
      reducedMotion: j['reducedMotion'] as bool? ?? d.reducedMotion,
      defaultQuality: j['defaultQuality'] as String? ?? d.defaultQuality,
      autoPlayNext: j['autoPlayNext'] as bool? ?? d.autoPlayNext,
      skipIntroPrompt: j['skipIntroPrompt'] as bool? ?? d.skipIntroPrompt,
      hardwareDecoding: j['hardwareDecoding'] as bool? ?? d.hardwareDecoding,
      preferredSubtitle: j['preferredSubtitle'] as String? ?? d.preferredSubtitle,
      subtitleSize: j['subtitleSize'] as String? ?? d.subtitleSize,
      subtitleBackground: j['subtitleBackground'] as String? ?? d.subtitleBackground,
      anibridgeEndpoint: j['anibridgeEndpoint'] as String? ?? d.anibridgeEndpoint,
      defaultStartupScreen: j['defaultStartupScreen'] as String? ?? d.defaultStartupScreen,
      autoCheckUpdates: j['autoCheckUpdates'] as bool? ?? d.autoCheckUpdates,
      anilistClientId: j['anilistClientId'] as String? ?? d.anilistClientId,
      autoSyncProgress: j['autoSyncProgress'] as bool? ?? d.autoSyncProgress,
      showAdultContent: j['showAdultContent'] as bool? ?? d.showAdultContent,
    );
  }
}

/// A GitHub release with a matching downloadable asset.
class ReleaseInfo {
  final String tagName;
  final String version;
  final String name;
  final String notes;
  final String htmlUrl;
  final DateTime? publishedAt;
  final String? assetName;
  final String? assetUrl;
  final int? assetSizeBytes;

  const ReleaseInfo({
    required this.tagName,
    required this.version,
    required this.name,
    required this.notes,
    required this.htmlUrl,
    this.publishedAt,
    this.assetName,
    this.assetUrl,
    this.assetSizeBytes,
  });
}

/// Result of an update check.
class UpdateCheckResult {
  final bool updateAvailable;
  final ReleaseInfo? release;
  final String currentVersion;
  final String? message;
  const UpdateCheckResult({
    required this.updateAvailable,
    this.release,
    required this.currentVersion,
    this.message,
  });
}
