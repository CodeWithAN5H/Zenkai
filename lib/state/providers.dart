import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api/anibridge_client.dart';
import '../data/api/anilist_client.dart';
import '../data/api/github_releases_client.dart';
import '../data/local_store.dart';
import '../data/models/models.dart';

// ---------------------------------------------------------------------------
// Infrastructure
// ---------------------------------------------------------------------------

final storeProvider = Provider<LocalStore>((ref) => throw UnimplementedError('Overridden at startup'));

final anilistClientProvider = Provider<AniListClient>((ref) => AniListClient());

final githubClientProvider = Provider<GitHubReleasesClient>((ref) => GitHubReleasesClient());

final anibridgeClientProvider = Provider<AniBridgeClient>((ref) {
  final endpoint = ref.watch(settingsProvider.select((s) => s.anibridgeEndpoint));
  return AniBridgeClient(baseUrl: endpoint.isEmpty ? AniBridgeClient.defaultBaseUrl : endpoint);
});

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(storeProvider).loadSettings();

  void _update(AppSettings next) {
    state = next;
    unawaited(ref.read(storeProvider).saveSettings(next));
  }

  void setOled(bool v) => _update(state.copyWith(oledBlack: v));
  void setCompactDensity(bool v) => _update(state.copyWith(compactDensity: v));
  void setReducedMotion(bool v) => _update(state.copyWith(reducedMotion: v));
  void setDefaultQuality(String v) => _update(state.copyWith(defaultQuality: v));
  void setAutoPlayNext(bool v) => _update(state.copyWith(autoPlayNext: v));
  void setSkipIntro(bool v) => _update(state.copyWith(skipIntroPrompt: v));
  void setHardwareDecoding(bool v) => _update(state.copyWith(hardwareDecoding: v));
  void setPreferredSubtitle(String v) => _update(state.copyWith(preferredSubtitle: v));
  void setSubtitleSize(String v) => _update(state.copyWith(subtitleSize: v));
  void setSubtitleBackground(String v) => _update(state.copyWith(subtitleBackground: v));
  void setAnibridgeEndpoint(String v) => _update(state.copyWith(anibridgeEndpoint: v.trim()));
  void setDefaultStartup(String v) => _update(state.copyWith(defaultStartupScreen: v));
  void setAutoCheckUpdates(bool v) => _update(state.copyWith(autoCheckUpdates: v));
  void setAnilistClientId(String v) => _update(state.copyWith(anilistClientId: v.trim()));
  void setAutoSync(bool v) => _update(state.copyWith(autoSyncProgress: v));
  void setShowAdultContent(bool v) {
    _update(state.copyWith(showAdultContent: v));
    ref.invalidate(feedsProvider);
    ref.invalidate(discoverProvider);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

// ---------------------------------------------------------------------------
// Auth
// ---------------------------------------------------------------------------

class AuthState {
  final String? token;
  final UserProfile? profile;
  final String? warning;
  const AuthState({this.token, this.profile, this.warning});

  bool get isConnected => token != null && profile != null;
}

class AuthNotifier extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final store = ref.read(storeProvider);
    final token = await store.readToken();
    if (token == null || token.isEmpty) {
      return const AuthState();
    }
    try {
      final profile = await ref.read(anilistClientProvider).viewer(token);
      return AuthState(token: token, profile: profile);
    } on AniListException catch (e) {
      if (e.statusCode == 401) {
        await store.writeToken(null);
        return const AuthState();
      }
      // Network failure: keep the token, mark the account as not verified.
      return AuthState(token: token, warning: e.message);
    }
  }

  Future<void> connect(String rawToken) async {
    final token = rawToken.trim();
    if (token.isEmpty) {
      throw const AniListException('Paste an AniList access token first.');
    }
    state = const AsyncLoading();
    try {
      final profile = await ref.read(anilistClientProvider).viewer(token);
      await ref.read(storeProvider).writeToken(token);
      state = AsyncData(AuthState(token: token, profile: profile));
      ref.invalidate(myAnimeProvider);
      ref.invalidate(feedsProvider);
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  Future<void> disconnect() async {
    await ref.read(storeProvider).writeToken(null);
    state = const AsyncData(AuthState());
    ref.invalidate(myAnimeProvider);
    ref.invalidate(feedsProvider);
    ref.invalidate(discoverProvider);
  }

  Future<void> refresh() async {
    final token = state.value?.token;
    if (token == null) return;
    try {
      final profile = await ref.read(anilistClientProvider).viewer(token);
      state = AsyncData(AuthState(token: token, profile: profile));
    } on AniListException catch (e) {
      if (e.statusCode == 401) {
        await ref.read(storeProvider).writeToken(null);
        state = const AsyncData(AuthState());
      } else {
        state = AsyncData(AuthState(token: token, profile: state.value?.profile, warning: e.message));
      }
    }
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

/// Convenience for widgets: the current token, if connected.
final authTokenProvider = Provider<String?>((ref) {
  return ref.watch(authProvider).value?.token;
});

// ---------------------------------------------------------------------------
// Home feeds
// ---------------------------------------------------------------------------

String currentSeasonName(DateTime now) {
  final m = now.month;
  if (m == 12 || m <= 2) return 'WINTER';
  if (m <= 5) return 'SPRING';
  if (m <= 8) return 'SUMMER';
  return 'FALL';
}

class HomeFeeds {
  final List<Anime> hero;
  final List<Anime> trending;
  final List<Anime> popular;
  final List<Anime> seasonal;
  final List<Anime> recommended;
  final String seasonLabel;
  final bool fromCache;

  const HomeFeeds({
    required this.hero,
    required this.trending,
    required this.popular,
    required this.seasonal,
    required this.recommended,
    required this.seasonLabel,
    this.fromCache = false,
  });
}

class FeedsNotifier extends AsyncNotifier<HomeFeeds> {
  static const _cacheKey = 'home_feeds';

  @override
  Future<HomeFeeds> build() async {
    final includeAdult = ref.watch(settingsProvider.select((s) => s.showAdultContent));
    final client = ref.read(anilistClientProvider);
    final now = DateTime.now();
    final season = currentSeasonName(now);
    final year = now.year;
    final myAnime = ref.watch(myAnimeProvider).value ?? const <ListStatus, List<Anime>>{};
    final watchingGenres = <String>[];
    for (final a in myAnime[ListStatus.current] ?? const <Anime>[]) {
      for (final g in a.genres) {
        if (!watchingGenres.contains(g)) watchingGenres.add(g);
      }
      if (watchingGenres.length >= 3) break;
    }

    try {
      final results = await Future.wait([
        client.trending(perPage: 15, includeAdult: includeAdult),
        client.popular(perPage: 15, includeAdult: includeAdult),
        client.seasonal(season: season, year: year, perPage: 15, includeAdult: includeAdult),
        client.recommended(genres: watchingGenres.take(3).toList(), includeAdult: includeAdult),
      ]);
      final trending = results[0];
      final popular = results[1];
      final seasonal = results[2];
      final recommended = results[3]
          .where((a) => !trending.any((t) => t.id == a.id) || true)
          .toList();
      final heroPool = trending.where((a) => (a.bannerUrl ?? '').isNotEmpty).toList();
      final hero = (heroPool.isNotEmpty ? heroPool : trending).take(5).toList();
      final seasonName = season[0] + season.substring(1).toLowerCase();
      final feeds = HomeFeeds(
        hero: hero,
        trending: trending,
        popular: popular,
        seasonal: seasonal,
        recommended: recommended.take(12).toList(),
        seasonLabel: '$seasonName $year',
      );
      unawaited(ref.read(storeProvider).putJson(_cacheKey, {
        'hero': hero.map((e) => e.toJson()).toList(),
        'trending': trending.map((e) => e.toJson()).toList(),
        'popular': popular.map((e) => e.toJson()).toList(),
        'seasonal': seasonal.map((e) => e.toJson()).toList(),
        'recommended': recommended.take(12).map((e) => e.toJson()).toList(),
        'seasonLabel': feeds.seasonLabel,
      }));
      return feeds;
    } catch (e) {
      final cached = ref.read(storeProvider).getJson(_cacheKey);
      if (cached is Map) {
        List<Anime> read(String key) => ((cached[key] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => Anime.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        return HomeFeeds(
          hero: read('hero'),
          trending: read('trending'),
          popular: read('popular'),
          seasonal: read('seasonal'),
          recommended: read('recommended'),
          seasonLabel: cached['seasonLabel']?.toString() ?? '$season $year',
          fromCache: true,
        );
      }
      rethrow;
    }
  }
}

final feedsProvider = AsyncNotifierProvider<FeedsNotifier, HomeFeeds>(FeedsNotifier.new);

// ---------------------------------------------------------------------------
// Discover
// ---------------------------------------------------------------------------

class DiscoverState {
  final String query;
  final Set<String> genres;
  final String mode;
  final String sort;
  final String? yearRange;
  final String? format;
  final String? status;
  final bool includeAdult;
  final List<Anime> results;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final bool fromCache;
  final int page;
  final bool hasMore;

  const DiscoverState({
    this.query = '',
    this.genres = const {},
    this.mode = 'All',
    this.sort = 'Popularity',
    this.yearRange,
    this.format,
    this.status,
    this.includeAdult = false,
    this.results = const [],
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.fromCache = false,
    this.page = 1,
    this.hasMore = false,
  });

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      genres.isNotEmpty ||
      mode != 'All' ||
      yearRange != null ||
      format != null ||
      status != null ||
      includeAdult;

  int get filterCount =>
      genres.length +
      (mode != 'All' ? 1 : 0) +
      (yearRange != null ? 1 : 0) +
      (format != null ? 1 : 0) +
      (status != null ? 1 : 0) +
      (query.trim().isNotEmpty ? 1 : 0) +
      (includeAdult ? 1 : 0);

  DiscoverState copyWith({
    String? query,
    Set<String>? genres,
    String? mode,
    String? sort,
    Object? yearRange = _sentinel,
    Object? format = _sentinel,
    Object? status = _sentinel,
    bool? includeAdult,
    List<Anime>? results,
    bool? loading,
    bool? loadingMore,
    Object? error = _sentinel,
    bool? fromCache,
    int? page,
    bool? hasMore,
  }) {
    return DiscoverState(
      query: query ?? this.query,
      genres: genres ?? this.genres,
      mode: mode ?? this.mode,
      sort: sort ?? this.sort,
      yearRange: yearRange == _sentinel ? this.yearRange : yearRange as String?,
      format: format == _sentinel ? this.format : format as String?,
      status: status == _sentinel ? this.status : status as String?,
      includeAdult: includeAdult ?? this.includeAdult,
      results: results ?? this.results,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      error: error == _sentinel ? this.error : error as String?,
      fromCache: fromCache ?? this.fromCache,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

const _sentinel = Object();

class DiscoverNotifier extends Notifier<DiscoverState> {
  Timer? _debounce;
  int _requestId = 0;

  @override
  DiscoverState build() {
    ref.onDispose(() => _debounce?.cancel());
    final includeAdult = ref.read(settingsProvider).showAdultContent;
    Future.microtask(search);
    return DiscoverState(loading: true, includeAdult: includeAdult);
  }

  void setQuery(String q) {
    state = state.copyWith(query: q);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), search);
  }

  void submitQueryNow() {
    _debounce?.cancel();
    search();
  }

  void setMode(String mode) {
    state = state.copyWith(mode: mode);
    search();
  }

  void toggleGenre(String g) {
    final next = Set<String>.from(state.genres);
    if (!next.remove(g)) next.add(g);
    state = state.copyWith(genres: next);
    search();
  }

  void applyPreset({Set<String>? genres, String? mode}) {
    if (genres != null) state = state.copyWith(genres: genres, mode: mode ?? state.mode);
    if (mode != null) state = state.copyWith(mode: mode);
    search();
  }

  void setSort(String sort) {
    state = state.copyWith(sort: sort);
    search();
  }

  void setYear(String? v) {
    state = state.copyWith(yearRange: v);
    search();
  }

  void setFormat(String? v) {
    state = state.copyWith(format: v);
    search();
  }

  void setStatus(String? v) {
    state = state.copyWith(status: v);
    search();
  }

  void reset() {
    _debounce?.cancel();
    state = const DiscoverState();
    search();
  }

  void setIncludeAdult(bool v) {
    state = state.copyWith(includeAdult: v);
    search();
  }

  /// Applies a group of filter changes in one request.
  void applyFilters({
    required String mode,
    required String sort,
    required Set<String> genres,
    required String? yearRange,
    required String? format,
    required String? status,
    bool? includeAdult,
  }) {
    _debounce?.cancel();
    state = state.copyWith(
      mode: mode,
      sort: sort,
      genres: genres,
      yearRange: yearRange,
      format: format,
      status: status,
      includeAdult: includeAdult,
    );
    search();
  }

  Future<void> search({bool loadMore = false}) async {
    final id = ++_requestId;
    final s = state;
    final now = DateTime.now();
    final season = currentSeasonName(now);
    final year = now.year;
    if (loadMore) {
      state = state.copyWith(loadingMore: true);
    } else {
      state = state.copyWith(loading: true, error: null, fromCache: false, page: 1);
    }
    final page = loadMore ? s.page + 1 : 1;
    try {
      final list = await ref.read(anilistClientProvider).search(
            query: s.query,
            genres: s.genres.toList(),
            mode: s.mode,
            sort: s.sort,
            yearRange: s.yearRange,
            format: s.format,
            status: s.status,
            season: season,
            seasonYear: year,
            page: page,
            perPage: 30,
            token: ref.read(authTokenProvider),
            includeAdult: ref.read(settingsProvider).showAdultContent && s.includeAdult,
          );
      if (id != _requestId) return;
      final merged = loadMore ? [...s.results, ...list] : list;
      state = state.copyWith(
        results: merged,
        loading: false,
        loadingMore: false,
        error: null,
        page: page,
        hasMore: list.length >= 30,
      );
      if (!loadMore && s.query.isEmpty && s.genres.isEmpty && s.mode == 'All') {
        unawaited(ref.read(storeProvider).putJson('discover_default', merged.map((e) => e.toJson()).toList()));
      }
    } on AniListException catch (e) {
      if (id != _requestId) return;
      if (!loadMore) {
        final cached = ref.read(storeProvider).getJson('discover_default');
        final canFallback = s.query.isEmpty && s.genres.isEmpty && s.mode == 'All' && cached is List;
        if (canFallback) {
          final list = cached
              .whereType<Map>()
              .map((m) => Anime.fromJson(Map<String, dynamic>.from(m)))
              .toList();
          state = state.copyWith(results: list, loading: false, error: null, fromCache: true);
          return;
        }
      }
      state = state.copyWith(loading: false, loadingMore: false, error: e.message);
    } catch (_) {
      if (id != _requestId) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        error: 'Unable to load AniList data. Check your connection and try again.',
      );
    }
  }
}

final discoverProvider = NotifierProvider<DiscoverNotifier, DiscoverState>(DiscoverNotifier.new);

// ---------------------------------------------------------------------------
// Anime details
// ---------------------------------------------------------------------------

final detailsProvider = FutureProvider.family<AnimeDetails, int>((ref, id) async {
  final token = ref.watch(authTokenProvider);
  final details = await ref.read(anilistClientProvider).mediaDetails(id, token: token);
  return details;
});

// ---------------------------------------------------------------------------
// AniBridge episode catalog
// ---------------------------------------------------------------------------

Map<String, dynamic> _catalogToJson(EpisodeCatalog c) => {
      'provider': c.provider,
      'sub': [
        for (final e in c.sub)
          {
            'id': e.routeId,
            'number': e.number,
            'title': e.title,
            'description': e.description,
            'image': e.image,
            'duration': e.durationSeconds,
            'airDate': e.airDate,
          }
      ],
      'dub': [
        for (final e in c.dub)
          {
            'id': e.routeId,
            'number': e.number,
            'title': e.title,
            'description': e.description,
            'image': e.image,
            'duration': e.durationSeconds,
            'airDate': e.airDate,
          }
      ],
    };

EpisodeCatalog? _catalogFromJson(dynamic json) {
  if (json is! Map) return null;
  final provider = json['provider']?.toString() ?? '';
  List<EpisodeInfo> read(String audio) {
    final raw = json[audio];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => EpisodeInfo.fromJson(Map<String, dynamic>.from(m), provider, audio))
        .where((e) => e.routeId.isNotEmpty)
        .toList();
  }

  return EpisodeCatalog(provider: provider, sub: read('sub'), dub: read('dub'));
}

/// Returns the episode list for an anime from AniBridge. Caches the last
/// successful response so details stay readable when AniBridge is unreachable.
final episodeCatalogProvider = FutureProvider.family<EpisodeCatalog?, int>((ref, anilistId) async {
  final client = ref.watch(anibridgeClientProvider);
  final store = ref.read(storeProvider);
  final key = 'episodes_$anilistId';
  try {
    final catalog = await client.fetchEpisodes(anilistId);
    if (catalog != null) {
      unawaited(store.putJson(key, _catalogToJson(catalog)));
    }
    return catalog;
  } on AniBridgeException {
    final cached = _catalogFromJson(store.getJson(key));
    if (cached != null) return cached;
    rethrow;
  }
});

// ---------------------------------------------------------------------------
// My Anime (AniList lists)
// ---------------------------------------------------------------------------

class MyAnimeNotifier extends AsyncNotifier<Map<ListStatus, List<Anime>>> {
  @override
  Future<Map<ListStatus, List<Anime>>> build() async {
    final auth = ref.watch(authProvider).value;
    if (auth?.token == null || auth?.profile == null) {
      return {};
    }
    final token = auth!.token!;
    try {
      final lists = await ref.read(anilistClientProvider).mediaList(auth.profile!.id, token: token);
      return lists;
    } on AniListException catch (e) {
      if (e.statusCode == 401) {
        await ref.read(authProvider.notifier).refresh();
      }
      rethrow;
    }
  }

  /// Applies [transform] locally, saves to AniList, and rolls back on failure.
  Future<void> _mutate(
    Anime anime,
    Future<ListEntry> Function(AniListClient client, String token, ListEntry? current) action, {
    ListEntry? localOverride,
    bool remove = false,
  }) async {
    final auth = ref.read(authProvider).value;
    final token = auth?.token;
    if (token == null) {
      throw const AniListException('Connect your AniList account in Settings to update your list.');
    }
    final before = Map<ListStatus, List<Anime>>.from(state.value ?? {});
    final currentEntry = anime.listEntry;
    // Optimistic local update.
    final updated = Map<ListStatus, List<Anime>>.from(before);
    for (final list in updated.values) {
      list.removeWhere((a) => a.id == anime.id);
    }
    final optimisticEntry = localOverride ??
        (currentEntry != null
            ? currentEntry
            : ListEntry(
                id: currentEntry?.id ?? 0,
                status: ListStatus.current,
                progress: 0,
              ));
    if (!remove) {
      final list = List<Anime>.from(updated[optimisticEntry.status] ?? const <Anime>[]);
      list.insert(0, anime.copyWith(listEntry: optimisticEntry));
      updated[optimisticEntry.status] = list;
    }
    state = AsyncData(updated);

    try {
      final saved = await action(ref.read(anilistClientProvider), token, currentEntry);
      if (remove) return;
      // Reconcile with the server response.
      final reconciled = Map<ListStatus, List<Anime>>.from(state.value ?? before);
      for (final list in reconciled.values) {
        list.removeWhere((a) => a.id == anime.id);
      }
      final list = List<Anime>.from(reconciled[saved.status] ?? const <Anime>[]);
      list.insert(0, anime.copyWith(listEntry: saved));
      reconciled[saved.status] = list;
      state = AsyncData(reconciled);
      ref.invalidate(detailsProvider(anime.id));
    } catch (e) {
      state = AsyncData(before);
      rethrow;
    }
  }

  Future<void> setProgress(Anime anime, int progress) async {
    final clamped = (progress < 0) ? 0 : (anime.episodes != null && progress > anime.episodes! ? anime.episodes! : progress);
    final current = anime.listEntry;
    var status = current?.status ?? ListStatus.current;
    if (status == ListStatus.planning && clamped > 0) {
      status = ListStatus.current;
    }
    if (anime.episodes != null && anime.episodes! > 0 && clamped >= anime.episodes! &&
        (status == ListStatus.current || status == ListStatus.planning)) {
      status = ListStatus.completed;
    }
    final override = ListEntry(
      id: current?.id ?? 0,
      status: status,
      progress: clamped,
      score: current?.score,
    );
    await _mutate(
      anime,
      (client, token, cur) => client.saveEntry(
        token,
        mediaId: anime.id,
        progress: clamped,
        status: status,
        entryId: cur?.id,
      ),
      localOverride: override,
    );
  }

  Future<void> increment(Anime anime, int delta) async {
    final current = anime.listEntry?.progress ?? 0;
    await setProgress(anime, current + delta);
  }

  Future<void> setStatus(Anime anime, ListStatus status) async {
    final current = anime.listEntry;
    final override = ListEntry(
      id: current?.id ?? 0,
      status: status,
      progress: current?.progress ?? 0,
      score: current?.score,
    );
    await _mutate(
      anime,
      (client, token, cur) => client.saveEntry(
        token,
        mediaId: anime.id,
        status: status,
        entryId: cur?.id,
      ),
      localOverride: override,
    );
  }

  Future<void> setScore(Anime anime, int score) async {
    final current = anime.listEntry;
    final override = ListEntry(
      id: current?.id ?? 0,
      status: current?.status ?? ListStatus.current,
      progress: current?.progress ?? 0,
      score: score,
    );
    await _mutate(
      anime,
      (client, token, cur) => client.saveEntry(
        token,
        mediaId: anime.id,
        score: score,
        entryId: cur?.id,
      ),
      localOverride: override,
    );
  }

  Future<void> remove(Anime anime) async {
    final entryId = anime.listEntry?.id;
    if (entryId == null) return;
    await _mutate(
      anime,
      (client, token, cur) => client.deleteEntry(token, entryId).then((_) => const ListEntry(id: 0, status: ListStatus.current, progress: 0)),
      remove: true,
    );
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

final myAnimeProvider =
    AsyncNotifierProvider<MyAnimeNotifier, Map<ListStatus, List<Anime>>>(MyAnimeNotifier.new);

// ---------------------------------------------------------------------------
// Local watch progress (Continue Watching)
// ---------------------------------------------------------------------------

class ProgressNotifier extends Notifier<Map<int, WatchProgress>> {
  Timer? _saveTimer;

  @override
  Map<int, WatchProgress> build() => ref.read(storeProvider).loadProgress();

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      unawaited(ref.read(storeProvider).saveProgress(state));
    });
  }

  void save(WatchProgress progress) {
    final next = Map<int, WatchProgress>.from(state);
    next[progress.animeId] = progress;
    state = next;
    _scheduleSave();
  }

  void remove(int animeId) {
    if (!state.containsKey(animeId)) return;
    final next = Map<int, WatchProgress>.from(state)..remove(animeId);
    state = next;
    _scheduleSave();
  }

  void restore(WatchProgress progress) {
    save(progress);
  }
}

final progressProvider = NotifierProvider<ProgressNotifier, Map<int, WatchProgress>>(ProgressNotifier.new);

/// Continue Watching entries, most recent first.
final continueWatchingProvider = Provider<List<WatchProgress>>((ref) {
  final map = ref.watch(progressProvider);
  final list = map.values.where((p) => p.durationMs > 0).toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return list;
});

// ---------------------------------------------------------------------------
// Update checking
// ---------------------------------------------------------------------------

class UpdateNotifier extends Notifier<UpdateCheckResult?> {
  @override
  UpdateCheckResult? build() => null;

  Future<UpdateCheckResult> check({required String currentVersion}) async {
    final release = await ref.read(githubClientProvider).latestRelease(currentVersion: currentVersion);
    if (release == null) {
      final result = UpdateCheckResult(
        updateAvailable: false,
        currentVersion: currentVersion,
        message: 'No releases have been published yet.',
      );
      state = result;
      return result;
    }
    final newer = GitHubReleasesClient.isNewer(release.version, currentVersion);
    final result = UpdateCheckResult(
      updateAvailable: newer,
      release: release,
      currentVersion: currentVersion,
      message: newer ? null : 'You are on the latest version.',
    );
    state = result;
    return result;
  }
}

final updateProvider = NotifierProvider<UpdateNotifier, UpdateCheckResult?>(UpdateNotifier.new);

/// Last update check time for throttling startup checks.
const lastUpdateCheckKey = 'zenkai.lastUpdateCheck';
