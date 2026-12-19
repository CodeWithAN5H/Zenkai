import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:window_manager/legacy.dart';

import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

bool get _isDesktopPlatform => !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

class WatchScreen extends ConsumerStatefulWidget {
  final int animeId;
  final int episode;
  const WatchScreen({super.key, required this.animeId, required this.episode});

  @override
  ConsumerState<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends ConsumerState<WatchScreen> {
  late final Player _player;
  late final VideoController _videoController;
  final _videoKey = GlobalKey<VideoState>();

  final _position = ValueNotifier<Duration>(Duration.zero);
  final _duration = ValueNotifier<Duration>(Duration.zero);
  final _buffered = ValueNotifier<Duration>(Duration.zero);
  final _playing = ValueNotifier<bool>(false);
  final _buffering = ValueNotifier<bool>(true);
  final _volume = ValueNotifier<double>(100);
  final _rate = ValueNotifier<double>(1.0);
  final _playerError = ValueNotifier<String?>(null);

  final List<StreamSubscription> _subs = [];
  final _drawerController = ScrollController();
  final _drawerSearch = TextEditingController();

  late final ProgressNotifier _progressNotifier;
  AnimeDetails? _details;
  EpisodeCatalog? _catalog;
  EpisodeInfo? _episode;
  List<EpisodeInfo> _episodes = const [];
  StreamResult? _streams;
  Map<String, String> _streamHeaders = const {};
  int _sourceIndex = 0;
  SubtitleTrackInfo? _activeSubtitle;
  bool _subtitlesOff = false;
  bool _audioOverride = false;

  bool _loading = true;
  bool _loadingStreams = false;
  String? _loadError;

  bool _hudVisible = true;
  Timer? _hudTimer;
  Timer? _errorTimer;
  bool _drawerOpen = true;
  bool _theatre = false;

  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);
  bool _syncedWatch = false;
  bool _completedHandled = false;
  bool _mobileFullscreen = false;
  bool _desktopFullscreen = false;
  bool _theatreBeforeFullscreen = false;
  bool _drawerBeforeFullscreen = true;
  String _drawerQuery = '';

  @override
  void initState() {
    super.initState();
    _progressNotifier = ref.read(progressProvider.notifier);
    _player = Player(configuration: const PlayerConfiguration(title: 'Zenkai'));
    _videoController = VideoController(_player);
    _listenPlayer();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  void _listenPlayer() {
    _subs.add(_player.stream.position.listen((d) {
      _position.value = d;
      _onPositionTick(d);
    }));
    _subs.add(_player.stream.duration.listen((d) => _duration.value = d));
    _subs.add(_player.stream.buffer.listen((d) => _buffered.value = d));
    _subs.add(_player.stream.playing.listen((v) {
      _playing.value = v;
      if (v) {
        _errorTimer?.cancel();
        if (_playerError.value != null) _playerError.value = null;
        _scheduleHudHide();
      }
    }));
    _subs.add(_player.stream.buffering.listen((v) => _buffering.value = v));
    _subs.add(_player.stream.volume.listen((v) => _volume.value = v));
    _subs.add(_player.stream.rate.listen((v) => _rate.value = v));
    _subs.add(_player.stream.error.listen((e) {
      if (e.trim().isEmpty) return;
      // mpv can report errors for one failed segment or decoder attempt while
      // playback (often audio) continues. Only show the error when playback
      // really stops, and never remove the video surface for it.
      final posBefore = _position.value;
      _errorTimer?.cancel();
      _errorTimer = Timer(const Duration(milliseconds: 1400), () {
        if (!mounted) return;
        final stillPlaying = _player.state.playing || _position.value > posBefore;
        if (stillPlaying) return;
        _playerError.value = _friendlyPlayerError(e);
        _showHud(autoHide: false);
      });
    }));
    _subs.add(_player.stream.completed.listen((done) {
      if (done) _onCompleted();
    }));
  }

  String _friendlyPlayerError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('403') || lower.contains('forbidden')) {
      return 'The stream server rejected this source. Try another source.';
    }
    if (lower.contains('404') || lower.contains('not found')) {
      return 'This stream is no longer available on the provider. Try another source.';
    }
    if (lower.contains('network') || lower.contains('failed to open') || lower.contains('connection')) {
      return 'Could not open the video stream. Check your connection or switch source.';
    }
    return 'Playback stopped unexpectedly. Try retrying or switching source.';
  }

  Future<void> _bootstrap() async {
    final detailsFuture = ref.read(detailsProvider(widget.animeId).future);
    try {
      final catalog = await ref.read(episodeCatalogProvider(widget.animeId).future);
      final details = await detailsFuture;
      if (!mounted) return;
      _details = details;
      _catalog = catalog;

      final profile = ref.read(settingsProvider);
      // Apply hardware decoding preference.
      if (!kIsWeb) {
        try {
          final platform = _player.platform;
          if (platform is NativePlayer) {
            await platform.setProperty('hwdec', profile.hardwareDecoding ? 'auto-safe' : 'no');
          }
        } catch (_) {}
      }

      if (catalog != null && catalog.sub.isEmpty && catalog.dub.isNotEmpty) {
        _audioOverride = true;
      }
      _episodes = _episodeListForCurrentAudio();
      if (_episodes.isEmpty) {
        setState(() {
          _loading = false;
          _loadError = 'AniBridge did not return any episodes for this anime on the available providers.';
        });
        return;
      }
      EpisodeInfo? ep;
      for (final e in _episodes) {
        if (e.number == widget.episode) {
          ep = e;
          break;
        }
      }
      ep ??= _episodes.firstWhere((e) => e.number >= widget.episode, orElse: () => _episodes.first);
      _episode = ep;
      await _loadStreams(initial: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString().replaceFirst('AniBridgeException: ', '').replaceFirst('AniListException: ', '');
      });
    }
  }

  List<EpisodeInfo> _episodeListForCurrentAudio() {
    final c = _catalog;
    if (c == null) return const [];
    final useDub = _audioOverride && c.dub.isNotEmpty;
    return useDub ? c.dub : (c.sub.isNotEmpty ? c.sub : c.dub);
  }

  String get _currentAudio {
    final c = _catalog;
    if (c == null) return 'sub';
    return _audioOverride && c.dub.isNotEmpty ? 'dub' : 'sub';
  }

  int _pickSourceIndex(List<StreamSource> sources, String preference) {
    if (sources.isEmpty) return 0;
    if (preference == 'Auto') return 0;
    final digits = preference.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    for (var i = 0; i < sources.length; i++) {
      final s = sources[i];
      if (s.qualityLabel.startsWith(preference) || s.url.contains(digits)) return i;
    }
    return 0;
  }

  Future<void> _loadStreams({bool initial = false, int? sourceIndex}) async {
    final ep = _episode;
    if (ep == null) return;
    setState(() {
      if (initial) _loading = true;
      _loadingStreams = true;
      _loadError = null;
      _completedHandled = false;
      _syncedWatch = false;
      _playerError.value = null;
      _subtitlesOff = false;
      _activeSubtitle = null;
    });
    try {
      final res = await ref.read(anibridgeClientProvider).fetchStreams(ep);
      if (!mounted) return;
      _streams = res;
      _streamHeaders = res.headers;
      if (res.sources.isEmpty) {
        setState(() {
          _loading = false;
          _loadingStreams = false;
          _loadError = 'AniBridge did not return a playable stream for Episode ${ep.number} on the provider "${ep.provider}".';
        });
        return;
      }
      final settings = ref.read(settingsProvider);
      final idx = (sourceIndex != null && sourceIndex >= 0 && sourceIndex < res.sources.length)
          ? sourceIndex
          : _pickSourceIndex(res.sources, settings.defaultQuality);
      _sourceIndex = idx;
      await _openSource(res.sources[idx], initial: initial);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingStreams = false;
      });
      _scrollDrawerToActive();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingStreams = false;
        _loadError = e.toString().replaceFirst('AniBridgeException: ', '');
      });
    }
  }

  Future<void> _openSource(StreamSource src, {bool initial = false, int? startAtMs}) async {
    _errorTimer?.cancel();
    _playerError.value = null;
    _position.value = Duration.zero;
    _buffered.value = Duration.zero;
    final headers = <String, String>{..._streamHeaders};
    if (src.referer != null && src.referer!.isNotEmpty) {
      headers['Referer'] = src.referer!;
      headers.putIfAbsent(
        'User-Agent',
        () => 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
      );
      try {
        headers.putIfAbsent('Origin', () => Uri.parse(src.referer!).origin);
      } catch (_) {}
    }
    try {
      await _player.open(Media(src.url, httpHeaders: headers.isEmpty ? null : headers), play: true);
    } catch (_) {
      _playerError.value = 'Could not open this stream. Try another source.';
    }
    await _applySubtitle(src);
    await _player.setVolume(_volume.value);
    await _player.setRate(_rate.value);

    // Resume locally saved playback position for this episode.
    final saved = ref.read(progressProvider)[widget.animeId];
    final ep = _episode;
    if (saved != null && ep != null && saved.episode == ep.number && startAtMs == null) {
      if (saved.positionMs > 15000 && saved.fraction < 0.92) {
        await _player.seek(Duration(milliseconds: saved.positionMs));
      }
    }
    if (startAtMs != null && startAtMs > 0) {
      await _player.seek(Duration(milliseconds: startAtMs));
    }
    if (initial || _hudVisible) _showHud();
  }

  List<SubtitleTrackInfo> _usableSubtitles(StreamSource src) {
    return src.subtitles.where((s) {
      final u = s.url.toLowerCase();
      return !u.contains('thumbnails') && !u.contains('/preview/');
    }).toList();
  }

  Future<void> _applySubtitle(StreamSource src, {SubtitleTrackInfo? forced, bool off = false}) async {
    final available = _usableSubtitles(src);
    final settings = ref.read(settingsProvider);
    if (off || forced == null && (_subtitlesOff || settings.preferredSubtitle == 'Off' || available.isEmpty)) {
      if (forced == null && (!off && available.isNotEmpty && _subtitlesOff == false && settings.preferredSubtitle != 'Off')) {
        // fall through to auto pick
      } else {
        _activeSubtitle = null;
        try {
          await _player.setSubtitleTrack(SubtitleTrack.no());
        } catch (_) {}
        return;
      }
    }
    SubtitleTrackInfo? pick = forced;
    if (pick == null) {
      final want = settings.preferredSubtitle.toLowerCase();
      final wantCode = want == 'japanese' ? 'ja' : 'en';
      for (final s in available) {
                              final lang = '${s.language ?? ''} ${s.label}'.toLowerCase();
        if (lang.contains(wantCode) || lang.contains(want)) {
          pick ??= s;
          if (s.isDefault) {
            pick = s;
            break;
          }
        }
      }
      pick ??= available.firstWhere((s) => s.isDefault, orElse: () => available.first);
    }
    _activeSubtitle = pick;
    try {
      await _player.setSubtitleTrack(SubtitleTrack.uri(pick.url, title: pick.label, language: pick.language));
    } catch (_) {
      _activeSubtitle = null;
      try {
        await _player.setSubtitleTrack(SubtitleTrack.no());
      } catch (_) {}
    }
  }

  // -------------------------------------------------------------------------
  // Playback tracking
  // -------------------------------------------------------------------------

  void _onPositionTick(Duration pos) {
    if (_completedHandled) return;
    // Playback is moving again: clear a non-fatal error banner.
    if (_playerError.value != null && pos > Duration.zero && _player.state.playing) {
      _playerError.value = null;
    }
    final dur = _duration.value;
    final now = DateTime.now();
    if (now.difference(_lastSave).inSeconds >= 4 || pos == Duration.zero) {
      _saveProgressNow(pos, dur);
    }
    if (dur > Duration.zero && !_syncedWatch) {
      final frac = pos.inMilliseconds / dur.inMilliseconds;
      if (frac >= 0.8) {
        _syncedWatch = true;
        _syncToAniList(markWatched: false);
      }
    }
  }

  void _saveProgressNow(Duration pos, Duration dur) {
    final a = _details?.anime;
    final ep = _episode;
    if (a == null || ep == null) return;
    if (dur <= Duration.zero) return;
    _lastSave = DateTime.now();
    _progressNotifier.save(WatchProgress(
      animeId: a.id,
      title: a.title,
      coverUrl: a.coverUrl,
      bannerUrl: a.bannerUrl ?? a.coverUrl,
      episode: ep.number,
      episodeTitle: ep.title,
      positionMs: pos.inMilliseconds.clamp(0, dur.inMilliseconds),
      durationMs: dur.inMilliseconds,
      totalEpisodes: a.episodes,
      provider: ep.provider,
      audio: ep.audio,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  Future<void> _syncToAniList({required bool markWatched, int? episodeNumber}) async {
    final settings = ref.read(settingsProvider);
    if (!settings.autoSyncProgress) return;
    final auth = ref.read(authProvider).value;
    if (auth?.token == null || auth?.profile == null) return;
    final details = _details ?? ref.read(detailsProvider(widget.animeId)).value;
    final ep = _episode;
    if (details == null || ep == null) return;
    final target = episodeNumber ?? ep.number;
    var anime = details.anime;
    // Use the freshest cached list entry so progress is never sent backwards.
    final cached = ref.read(myAnimeProvider).value;
    if (cached != null) {
      for (final list in cached.values) {
        for (final a in list) {
          if (a.id == anime.id) {
            anime = anime.copyWith(listEntry: a.listEntry);
            break;
          }
        }
      }
    }
    final entry = anime.listEntry;
    if (entry != null && entry.progress >= target) return;
    try {
      await ref.read(myAnimeProvider.notifier).setProgress(anime, target);
      if (mounted) {
        ZenkaiToast.show(context, 'AniList synced: ${anime.title} → Ep $target');
      }
    } catch (_) {
      // Silent failure: progress is still saved locally.
    }
  }

  void _onCompleted() {
    if (_completedHandled) return;
    _completedHandled = true;
    final ep = _episode;
    final dur = _duration.value;
    if (ep != null && dur > Duration.zero) {
      _saveProgressNow(dur, dur);
    }
    if (ep != null) {
      _syncedWatch = true;
      _syncToAniList(markWatched: true, episodeNumber: ep.number);
    }
    final settings = ref.read(settingsProvider);
    if (settings.autoPlayNext) {
      final next = _adjacentEpisode(1);
      if (next != null) {
        _switchEpisode(next);
      }
    }
  }

  Future<void> _markWatched() async {
    final ep = _episode;
    final dur = _duration.value;
    if (ep == null || dur <= Duration.zero) return;
    _saveProgressNow(dur, dur);
    _completedHandled = true;
    ZenkaiToast.show(context, 'Episode ${ep.number} marked as watched');
    await _syncToAniList(markWatched: true, episodeNumber: ep.number);
  }

  EpisodeInfo? _adjacentEpisode(int delta) {
    final ep = _episode;
    if (ep == null) return null;
    final list = _episodes;
    final idx = list.indexWhere((e) => e.number == ep.number);
    if (idx < 0) return null;
    final nextIdx = idx + delta;
    if (nextIdx < 0 || nextIdx >= list.length) return null;
    return list[nextIdx];
  }

  void _switchEpisode(EpisodeInfo ep) {
    _saveCurrentBeforeLeave();
    context.go('/watch/${widget.animeId}/${ep.number}');
  }

  void _saveCurrentBeforeLeave() {
    final dur = _duration.value;
    if (dur > Duration.zero && _episode != null) {
      _saveProgressNow(_position.value, dur);
    }
  }

  Future<void> _switchAudio(bool dub) async {
    final c = _catalog;
    final ep = _episode;
    if (c == null || ep == null) return;
    final targetList = dub ? c.dub : c.sub;
    if (targetList.isEmpty) return;
    EpisodeInfo? match;
    for (final e in targetList) {
      if (e.number == ep.number) {
        match = e;
        break;
      }
    }
    match ??= targetList.first;
    setState(() {
      _audioOverride = dub;
      _episodes = targetList;
      _episode = match;
    });
    await _loadStreams(initial: false);
  }

  void _switchSource(int index) {
    final sources = _streams?.sources;
    if (sources == null || index < 0 || index >= sources.length) return;
    final wasPos = _position.value;
    setState(() {
      _sourceIndex = index;
      _loadingStreams = true;
      _subtitlesOff = false;
      _completedHandled = false;
    });
    _playerError.value = null;
    _openSource(sources[index], startAtMs: wasPos.inMilliseconds).then((_) {
      if (mounted) {
        setState(() => _loadingStreams = false);
        ZenkaiToast.show(context, 'Switched to ${sources[index].server} • ${sources[index].qualityLabel}');
      }
    });
  }

  // -------------------------------------------------------------------------
  // HUD
  // -------------------------------------------------------------------------

  void _showHud({bool autoHide = true}) {
    if (mounted && !_hudVisible) setState(() => _hudVisible = true);
    _hudTimer?.cancel();
    if (autoHide) _scheduleHudHide();
  }

  void _scheduleHudHide() {
    _hudTimer?.cancel();
    _hudTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted && _playing.value && !_hudPinned) {
        setState(() => _hudVisible = false);
      }
    });
  }

  bool get _hudPinned => _showSourceMenu || _showSubMenu || _showSpeedMenu;
  bool _showSourceMenu = false;
  bool _showSubMenu = false;
  bool _showSpeedMenu = false;

  void _toggleHud() {
    if (_hudVisible) {
      _hudTimer?.cancel();
      setState(() => _hudVisible = false);
    } else {
      _showHud();
    }
  }

  Future<void> _togglePlay() async {
    if (_player.state.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
    _showHud();
  }

  Future<void> _seekBy(int seconds) async {
    final dur = _duration.value;
    var target = _position.value + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (dur > Duration.zero && target > dur) target = dur;
    await _player.seek(target);
    _showHud();
  }

  void _toggleMute() {
    if (_player.state.volume > 0) {
      _player.setVolume(0);
    } else {
      _player.setVolume(100);
    }
  }

  Future<void> _toggleFullscreen() async {
    if (_isDesktopPlatform) {
      // Use the app window for fullscreen instead of media_kit's fullscreen
      // route. The route replaces our player frame, so the HUD, keyboard
      // shortcuts and the Exit button all disappear. Keep our own frame and
      // resize the window with window_manager.
      final next = !_desktopFullscreen;
      if (next) {
        _theatreBeforeFullscreen = _theatre;
        _drawerBeforeFullscreen = _drawerOpen;
      }
      setState(() {
        _desktopFullscreen = next;
        if (next) {
          _theatre = true;
          _drawerOpen = false;
        } else {
          _theatre = _theatreBeforeFullscreen;
          _drawerOpen = _drawerBeforeFullscreen;
        }
      });
      try {
        await windowManager.setFullScreen(next);
      } catch (_) {}
      _showHud();
    } else {
      if (_mobileFullscreen) {
        await _exitMobileFullscreen();
      } else {
        await _enterMobileFullscreen();
      }
    }
  }

  Future<void> _enterMobileFullscreen() async {
    if (!mounted) return;
    setState(() => _mobileFullscreen = true);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _showHud();
  }

  Future<void> _exitMobileFullscreen() async {
    if (!mounted) return;
    setState(() => _mobileFullscreen = false);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  Future<void> _goBack() async {
    _saveCurrentBeforeLeave();
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      context.go('/anime/${widget.animeId}');
    }
  }

  void _switchSourceSheet(BuildContext context) {
    final sources = _streams?.sources ?? const [];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ZenkaiColors.surfaceModal,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: ZenkaiSheetScroll(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0x38FFFFFF), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('Streaming Sources', style: ZText.h3()),
                  const Spacer(),
                  Text(_episode?.provider ?? '', style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textSecondary)),
                ],
              ),
              const SizedBox(height: 10),
              if (sources.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No sources returned by AniBridge for this episode.', style: TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary)),
                ),
              Column(
                children: [
                  for (var i = 0; i < sources.length; i++)
                    _OptionRow(
                      title: '${sources[i].server} • ${sources[i].qualityLabel}',
                      subtitle: '${sources[i].type.toUpperCase()} • ${sources[i].audio.toUpperCase()}${sources[i].subtitleType != null ? ' • ${sources[i].subtitleType}' : ''}',
                      selected: i == _sourceIndex,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _switchSource(i);
                      },
                    ),
                ],
              ),
              if ((_catalog?.sub.isNotEmpty ?? false) && (_catalog?.dub.isNotEmpty ?? false)) ...[
                const SizedBox(height: 12),
                Text('AUDIO', style: ZText.overline),
                const SizedBox(height: 6),
                _OptionRow(
                  title: 'Japanese (Sub)',
                  selected: _currentAudio == 'sub',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _switchAudio(false);
                  },
                ),
                _OptionRow(
                  title: 'English (Dub)',
                  selected: _currentAudio == 'dub',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _switchAudio(true);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _subtitleSheet(BuildContext context) {
    final sources = _streams?.sources ?? const [];
    if (sources.isEmpty) return;
    final src = sources[_sourceIndex.clamp(0, sources.length - 1)];
    final available = _usableSubtitles(src);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ZenkaiColors.surfaceModal,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: ZenkaiSheetScroll(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0x38FFFFFF), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Text('Subtitles', style: ZText.h3()),
              const SizedBox(height: 10),
              if (available.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    'This stream has no selectable subtitle tracks (hardsub or burned-in subtitles).',
                    style: TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary),
                  ),
                ),
              _OptionRow(
                title: 'Off',
                selected: _subtitlesOff || _activeSubtitle == null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _subtitlesOff = true);
                  _applySubtitle(src, off: true);
                },
              ),
              for (final s in available)
                _OptionRow(
                  title: s.label + ((s.language ?? '').isNotEmpty ? ' (${s.language})' : ''),
                  selected: !_subtitlesOff && _activeSubtitle?.url == s.url,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _subtitlesOff = false);
                    _applySubtitle(src, forced: s);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _speedSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ZenkaiColors.surfaceModal,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: ZenkaiSheetScroll(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0x38FFFFFF), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Text('Playback Speed', style: ZText.h3()),
              const SizedBox(height: 8),
              for (final rate in const [0.5, 1.0, 1.25, 1.5, 2.0])
                _OptionRow(
                  title: '${rate}x',
                  selected: (_rate.value - rate).abs() < 0.01,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _player.setRate(rate);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final desktopLayout = _isDesktopPlatform && size.width >= 900;
    final mobileLandscape = !_isDesktopPlatform && (size.width > size.height) && !_mobileFullscreen == false;
    final landscapeMode = !_isDesktopPlatform && (size.width > size.height || _mobileFullscreen);

    if (desktopLayout) {
      return _buildDesktop(context);
    }
    if (landscapeMode || mobileLandscape) {
      return _buildMobileLandscape(context);
    }
    return _buildMobilePortrait(context);
  }

  Widget _keyboardWrapper(BuildContext context, Widget child) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): _togglePlay,
        const SingleActivator(LogicalKeyboardKey.keyF): _toggleFullscreen,
        const SingleActivator(LogicalKeyboardKey.keyE): () {
          if (!isCompact(context) && !_desktopFullscreen) {
            setState(() => _drawerOpen = !_drawerOpen);
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _seekBy(-10),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _seekBy(10),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_desktopFullscreen) {
            _toggleFullscreen();
          } else if (_mobileFullscreen) {
            _exitMobileFullscreen();
          } else if (!isCompact(context)) {
            _goBack();
          }
        },
      },
      child: Focus(autofocus: true, child: child),
    );
  }

  // -------------------------------------------------------------------------
  // Desktop layout
  // -------------------------------------------------------------------------

  Widget _buildDesktop(BuildContext context) {
    final showDrawer = _drawerOpen && !_theatre;
    return _keyboardWrapper(
      context,
      Scaffold(
        backgroundColor: ZenkaiColors.bgObsidian,
        body: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      color: ZenkaiColors.bgObsidian,
                      alignment: Alignment.center,
                      child: _buildPlayerFrame(context, desktop: true),
                    ),
                  ),
                  if (!_theatre) _buildBelowStrip(context, desktop: true),
                ],
              ),
            ),
            if (showDrawer) _buildDrawer(context, desktop: true),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Mobile portrait
  // -------------------------------------------------------------------------

  Widget _buildMobilePortrait(BuildContext context) {
    final ep = _episode;
    final anime = _details?.anime;
    return _keyboardWrapper(
      context,
      Scaffold(
        backgroundColor: ZenkaiColors.bgObsidian,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(color: const Color(0xFF030406), child: _buildPlayerFrame(context, desktop: false)),
              ),
              Expanded(
                child: Container(
                  color: ZenkaiColors.bgCanvas,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: ZenkaiColors.borderSubtle)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              anime?.title ?? 'Loading...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textSecondary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ep != null ? 'EP ${formatEpisodeNumber(ep.number)} • ${ep.title}' : 'Preparing episode...',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontFamily: ZText.sans, fontSize: 16, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 36,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  if (_adjacentEpisode(-1) != null)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ZenkaiChip(
                                        label: 'Prev',
                                        height: 36,
                                        icon: Icons.skip_previous_rounded,
                                        onTap: () => _switchEpisode(_adjacentEpisode(-1)!),
                                      ),
                                    ),
                                  if (_adjacentEpisode(1) != null)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ZenkaiChip(
                                        label: 'Next',
                                        height: 36,
                                        icon: Icons.skip_next_rounded,
                                        onTap: () => _switchEpisode(_adjacentEpisode(1)!),
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ZenkaiChip(
                                      label: 'Source: ${_currentSourceName()}',
                                      height: 36,
                                      icon: Icons.dns_outlined,
                                      onTap: () => _switchSourceSheet(context),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ZenkaiChip(
                                      label: _currentSubtitleLabel(),
                                      height: 36,
                                      icon: Icons.closed_caption_outlined,
                                      onTap: () => _subtitleSheet(context),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ZenkaiChip(
                                      label: 'Speed: ${_rate.value}x',
                                      height: 36,
                                      icon: Icons.speed_rounded,
                                      onTap: () => _speedSheet(context),
                                    ),
                                  ),
                                  ZenkaiChip(
                                    label: 'Mark Watched',
                                    height: 36,
                                    icon: Icons.check_circle_outline,
                                    onTap: _markWatched,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Row(
                          children: [
                            Text('UP NEXT', style: ZText.overline),
                            const Spacer(),
                            if (ep != null)
                              Text(
                                'AniList: ${anime?.listEntry?.progress ?? 0}/${anime?.episodes ?? '?'} • ${_currentAudio == 'dub' ? 'Dub' : 'Sub'}',
                                style: ZText.meta.copyWith(fontSize: 11.5),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                        child: _buildEpisodeList(context, compact: true, activeCompact: true),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _currentSourceName() {
    final s = _streams?.sources;
    if (s == null || s.isEmpty) return 'None';
    final src = s[_sourceIndex.clamp(0, s.length - 1)];
    return '${src.server} (${src.qualityLabel})';
  }

  String _currentSubtitleLabel() {
    if (_activeSubtitle == null || _subtitlesOff) return 'Sub: Off';
    return 'Sub: ${_activeSubtitle!.label}';
  }

  // -------------------------------------------------------------------------
  // Mobile landscape / fullscreen
  // -------------------------------------------------------------------------

  Widget _buildMobileLandscape(BuildContext context) {
    return _keyboardWrapper(
      context,
      Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: const Color(0xFF000000), child: _buildPlayerFrame(context, desktop: false, landscape: true)),
            if (_drawerOpen)
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: 300,
                child: _buildDrawer(context, desktop: false),
              ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Player frame + HUD
  // -------------------------------------------------------------------------

  Widget _buildPlayerFrame(BuildContext context, {required bool desktop, bool landscape = false}) {
    final ep = _episode;
    final src = (_streams?.sources.isNotEmpty ?? false)
        ? _streams!.sources[_sourceIndex.clamp(0, _streams!.sources.length - 1)]
        : null;
    // Keep the video surface mounted when a player error is reported, so
    // audio that keeps playing is not left on a black screen.
    final hasVideo = src != null && _loadError == null;

    final subtitleStyle = _subtitleStyle();
    final playerSurface = RepaintBoundary(
      child: Video(
        key: _videoKey,
        controller: _videoController,
        controls: NoVideoControls,
        fit: BoxFit.contain,
        fill: const Color(0xFF000000),
        subtitleViewConfiguration: SubtitleViewConfiguration(
          style: subtitleStyle,
          padding: EdgeInsets.fromLTRB(16, 0, 16, _hudVisible ? (desktop ? 96 : 60) : 24),
        ),
      ),
    );

    Widget frame = Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF030406)),
        if (hasVideo)
          Center(
            child: desktop
                ? AspectRatio(aspectRatio: 16 / 9, child: playerSurface)
                : playerSurface,
          ),
        if (_loading || _loadingStreams)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 2.5, color: ZenkaiColors.accentPrimary)),
                const SizedBox(height: 14),
                Text(
                  _loading ? 'Loading stream from AniBridge...' : 'Fetching playable sources...',
                  style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary),
                ),
                if (ep != null) ...[
                  const SizedBox(height: 4),
                  Text('EP ${formatEpisodeNumber(ep.number)} • ${ep.title}', style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textTertiary)),
                ],
              ],
            ),
          ),
        if (_loadError != null && !_loading)
          Center(
            child: SingleChildScrollView(
              child: ZenkaiStatePanel(
                isError: true,
                icon: Icons.warning_amber_rounded,
                title: 'Streaming source unavailable',
                description: _loadError!,
                actions: [
                  ZenkaiButton(
                    label: 'Switch Source',
                    variant: ZenkaiButtonVariant.accent,
                    onPressed: _streams != null && _streams!.sources.isNotEmpty
                        ? () => _switchSource((_sourceIndex + 1) % _streams!.sources.length)
                        : () => _loadStreams(initial: true),
                  ),
                  ZenkaiButton(
                    label: 'Retry',
                    onPressed: () => _loadStreams(initial: true),
                  ),
                  ZenkaiButton(
                    label: 'Back to Details',
                    onPressed: _goBack,
                  ),
                ],
              ),
            ),
          ),
        // Buffering spinner while playing.
        if (hasVideo && !_loading)
          ValueListenableBuilder<bool>(
            valueListenable: _buffering,
            builder: (context, buffering, _) {
              if (!buffering) return const SizedBox.shrink();
              return const Center(
                child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white70)),
              );
            },
          ),
        // Tap / hover layer to toggle HUD.
        if (hasVideo)
          Positioned.fill(
            child: MouseRegion(
              onHover: (_) {
                if (desktop) _showHud();
              },
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: desktop ? null : _toggleHud,
                onDoubleTapDown: desktop
                    ? null
                    : (details) {
                        final width = context.size?.width ?? 1;
                        final dx = details.localPosition.dx;
                        if (dx < width * 0.35) {
                          _seekBy(-10);
                        } else if (dx > width * 0.65) {
                          _seekBy(10);
                        } else {
                          _togglePlay();
                        }
                      },
                child: const SizedBox.expand(),
              ),
            ),
          ),
        // Playback error overlay.
        ValueListenableBuilder<String?>(
          valueListenable: _playerError,
          builder: (context, err, _) {
            if (err == null) return const SizedBox.shrink();
            return Positioned(
              top: 64,
              left: 16,
              right: 16,
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 520),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xF2212631),
                    borderRadius: BorderRadius.circular(ZenkaiRadii.md),
                    border: Border.all(color: const Color(0x59E55353)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 18, color: ZenkaiColors.error),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(err, style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textPrimary)),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => _switchSource((_sourceIndex + 1) % ((_streams?.sources.length ?? 1).clamp(1, 1 << 20))),
                        child: const Text(
                          'Next source',
                          style: TextStyle(fontFamily: ZText.sans, fontSize: 12.5, fontWeight: FontWeight.w600, color: ZenkaiColors.accentText),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        // Skip intro / outro prompt (uses AniBridge timestamps).
        if (hasVideo)
          ValueListenableBuilder<Duration>(
            valueListenable: _position,
            builder: (context, pos, _) {
              final settings = ref.read(settingsProvider);
              if (!settings.skipIntroPrompt) return const SizedBox.shrink();
              final secs = pos.inSeconds;
              SkipRange? range;
              String label = 'Skip Intro';
              if (src.intro != null && secs >= src.intro!.startSeconds && secs < src.intro!.endSeconds) {
                range = src.intro;
              } else if (src.outro != null && secs >= src.outro!.startSeconds && secs < src.outro!.endSeconds) {
                range = src.outro;
                label = 'Skip Outro';
              }
              if (range == null) return const SizedBox.shrink();
              return Positioned(
                right: 20,
                bottom: _hudVisible ? (desktop ? 104 : 76) : 20,
                child: ZenkaiButton(
                  label: label,
                  icon: Icons.skip_next_rounded,
                  variant: ZenkaiButtonVariant.secondary,
                  height: 36,
                  onPressed: () => _player.seek(Duration(seconds: range!.endSeconds)),
                ),
              );
            },
          ),
        // HUD overlay.
        if (hasVideo || ep != null)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_hudVisible,
              child: AnimatedOpacity(
                opacity: _hudVisible ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOut,
                child: Column(
                  children: [
                    _buildHudTop(context, desktop: desktop, landscape: landscape, src: src),
                    const Spacer(),
                    if (hasVideo) _buildHudBottom(context, desktop: desktop, landscape: landscape, src: src),
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    if (desktop) {
      return ClipRect(child: frame);
    }
    return frame;
  }

  TextStyle _subtitleStyle() {
    final settings = ref.read(settingsProvider);
    final size = switch (settings.subtitleSize) {
      'Small' => 18.0,
      'Large' => 28.0,
      _ => 23.0,
    };
    final bg = switch (settings.subtitleBackground) {
      'None' => Colors.transparent,
      'Solid' => const Color(0xE6000000),
      _ => const Color(0x73000000),
    };
    return TextStyle(
      fontFamily: ZText.sans,
      fontSize: size,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: Colors.white,
      backgroundColor: bg,
      shadows: settings.subtitleBackground == 'None'
          ? const [Shadow(color: Colors.black, blurRadius: 4, offset: Offset(0, 1))]
          : null,
    );
  }

  Widget _buildHudTop(BuildContext context, {required bool desktop, required bool landscape, StreamSource? src}) {
    final ep = _episode;
    final anime = _details?.anime;
    return Container(
      padding: EdgeInsets.fromLTRB(desktop ? 22 : 12, desktop ? 16 : 10, desktop ? 22 : 12, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xDB07080A), Color(0x0007080A)],
        ),
      ),
      child: Row(
        children: [
          ZenkaiButton(
            label: desktop ? 'Back' : '',
            icon: Icons.arrow_back_rounded,
            height: 34,
            padding: desktop ? const EdgeInsets.symmetric(horizontal: 10) : EdgeInsets.zero,
            onPressed: _goBack,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (anime != null)
                  Text(
                    anime.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: ZText.sans, fontSize: desktop ? 12 : 11, color: ZenkaiColors.textSecondary),
                  ),
                if (ep != null)
                  Text(
                    'EP ${formatEpisodeNumber(ep.number)} • ${ep.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: ZText.sans,
                      fontSize: desktop ? 14 : 12.5,
                      fontWeight: FontWeight.w600,
                      color: ZenkaiColors.textPrimary,
                    ),
                  ),
              ],
            ),
          ),
          if (desktop) ...[
            if (src != null)
              Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xBF0B0C0F),
                  borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
                  border: Border.all(color: ZenkaiColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Text('AniBridge', style: const TextStyle(fontFamily: ZText.sans, fontSize: 11.5, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary)),
                    const SizedBox(width: 4),
                    Text('• ${src.qualityLabel}', style: ZText.monoStyle.copyWith(fontSize: 11, color: ZenkaiColors.textSecondary)),
                  ],
                ),
              ),
            const SizedBox(width: 8),
            ZenkaiButton(
              label: _drawerOpen ? 'Hide Episodes' : 'Episodes',
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: () {
                if (_desktopFullscreen) {
                  _toggleFullscreen();
                  return;
                }
                setState(() {
                  _drawerOpen = !_drawerOpen;
                  if (_drawerOpen) _theatre = false;
                });
              },
            ),
            const SizedBox(width: 8),
            ZenkaiButton(
              label: '',
              icon: Icons.fullscreen_rounded,
              variant: ZenkaiButtonVariant.secondary,
              height: 32,
              padding: EdgeInsets.zero,
              tooltip: 'Distraction-free mode (E)',
              onPressed: () {
                if (_desktopFullscreen) {
                  _toggleFullscreen();
                  return;
                }
                setState(() {
                  _theatre = !_theatre;
                  if (_theatre && _drawerOpen) _drawerOpen = false;
                  if (!_theatre) _drawerOpen = true;
                });
              },
            ),
          ] else ...[
            ZenkaiButton(
              label: '',
              icon: Icons.list_rounded,
              variant: ZenkaiButtonVariant.secondary,
              height: 34,
              padding: EdgeInsets.zero,
              tooltip: 'Episodes',
              onPressed: () => setState(() => _drawerOpen = !_drawerOpen),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHudBottom(BuildContext context, {required bool desktop, required bool landscape, required StreamSource src}) {
    final subtitlesAvailable = _usableSubtitles(src).isNotEmpty;
    final sources = _streams?.sources ?? const [];
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 520;

    return Container(
      padding: EdgeInsets.fromLTRB(desktop ? 22 : 12, 26, desktop ? 22 : 12, desktop ? 16 : 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xEB07080A), Color(0x8007080A), Color(0x0007080A)],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Scrubber(
            position: _position,
            duration: _duration,
            buffered: _buffered,
            onSeek: (d) {
              _player.seek(d);
              _showHud();
            },
            onHover: () => _showHud(autoHide: true),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              // Left transport cluster
              ValueListenableBuilder<bool>(
                valueListenable: _playing,
                builder: (context, playing, _) => _PlayerIconButton(
                  icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  tooltip: playing ? 'Pause (Space)' : 'Play (Space)',
                  onTap: _togglePlay,
                  size: desktop ? 36 : 34,
                ),
              ),
              if (desktop || landscape) ...[
                _PlayerIconButton(
                  icon: Icons.skip_previous_rounded,
                  tooltip: 'Previous Episode',
                  onTap: _adjacentEpisode(-1) == null ? null : () => _switchEpisode(_adjacentEpisode(-1)!),
                  size: desktop ? 36 : 32,
                ),
                _PlayerIconButton(
                  icon: Icons.skip_next_rounded,
                  tooltip: 'Next Episode',
                  onTap: _adjacentEpisode(1) == null ? null : () => _switchEpisode(_adjacentEpisode(1)!),
                  size: desktop ? 36 : 32,
                ),
              ],
              _PlayerIconButton(
                icon: Icons.replay_10_rounded,
                tooltip: '-10 seconds',
                onTap: () => _seekBy(-10),
                size: desktop ? 36 : 32,
              ),
              _PlayerIconButton(
                icon: Icons.forward_10_rounded,
                tooltip: '+10 seconds',
                onTap: () => _seekBy(10),
                size: desktop ? 36 : 32,
              ),
              if (desktop) ...[
                _PlayerIconButton(
                  icon: _volume.value <= 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  tooltip: 'Mute / Unmute',
                  onTap: _toggleMute,
                  size: 36,
                ),
                SizedBox(
                  width: 78,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                      activeTrackColor: ZenkaiColors.textPrimary,
                      inactiveTrackColor: const Color(0x3DFFFFFF),
                      thumbColor: ZenkaiColors.textPrimary,
                      overlayColor: ZenkaiColors.surfaceHover,
                    ),
                    child: Slider(
                      min: 0,
                      max: 100,
                      value: _volume.value.clamp(0, 100),
                      onChanged: (v) => _player.setVolume(v),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              ValueListenableBuilder<Duration>(
                valueListenable: _position,
                builder: (context, pos, _) => ValueListenableBuilder<Duration>(
                  valueListenable: _duration,
                  builder: (context, dur, _) => Text(
                    '${formatDuration(pos)} / ${formatDuration(dur)}',
                    style: ZText.monoStyle.copyWith(fontSize: desktop ? 12 : 10.5, color: ZenkaiColors.textSecondary),
                  ),
                ),
              ),
              const Spacer(),
              if (desktop) ...[
                // Subtitles
                if (subtitlesAvailable)
                  _HudMenu<String>(
                    label: _subtitlesOff || _activeSubtitle == null ? 'CC: Off' : 'CC: ${_activeSubtitle!.label}',
                    tooltip: 'Subtitles',
                    onOpenChanged: (v) => _showSubMenu = v,
                    items: [
                      _HudMenuItem(value: '__off__', label: 'Off', selected: _subtitlesOff || _activeSubtitle == null),
                      for (final s in _usableSubtitles(src))
                        _HudMenuItem(value: s.url, label: '${s.label}${(s.language ?? '').isNotEmpty ? ' (${s.language})' : ''}', selected: !_subtitlesOff && _activeSubtitle?.url == s.url),
                    ],
                    onSelected: (value) {
                      if (value == '__off__') {
                        setState(() => _subtitlesOff = true);
                        _applySubtitle(src, off: true);
                      } else {
                        final track = _usableSubtitles(src).firstWhere((s) => s.url == value, orElse: () => _usableSubtitles(src).first);
                        setState(() => _subtitlesOff = false);
                        _applySubtitle(src, forced: track);
                      }
                    },
                  )
                else
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text('Hardsub', style: TextStyle(fontFamily: ZText.mono, fontSize: 11, color: ZenkaiColors.textTertiary)),
                  ),
                const SizedBox(width: 4),
                // Source
                _HudMenu<String>(
                  label: '${src.server} • ${src.qualityLabel}',
                  tooltip: 'AniBridge sources',
                  onOpenChanged: (v) => _showSourceMenu = v,
                  items: [
                    for (var i = 0; i < sources.length; i++)
                      _HudMenuItem(
                        value: 'src:$i',
                        label: '${sources[i].server} • ${sources[i].qualityLabel} ${sources[i].type.toUpperCase()}${sources[i].audio == 'dub' ? ' • DUB' : ''}',
                        selected: i == _sourceIndex,
                      ),
                    if ((_catalog?.sub.isNotEmpty ?? false) && (_catalog?.dub.isNotEmpty ?? false)) ...[
                      const _HudMenuItem(value: '__divider__', label: '', divider: true),
                      _HudMenuItem(value: 'audio:sub', label: 'Audio: Japanese (Sub)', selected: _currentAudio == 'sub'),
                      _HudMenuItem(value: 'audio:dub', label: 'Audio: English (Dub)', selected: _currentAudio == 'dub'),
                    ],
                  ],
                  onSelected: (value) {
                    if (value.startsWith('src:')) {
                      _switchSource(int.tryParse(value.substring(4)) ?? 0);
                    } else if (value == 'audio:sub') {
                      _switchAudio(false);
                    } else if (value == 'audio:dub') {
                      _switchAudio(true);
                    }
                  },
                ),
                const SizedBox(width: 4),
                // Speed
                _HudMenu<double>(
                  label: '${_rate.value == _rate.value.roundToDouble() ? _rate.value.toStringAsFixed(1) : _rate.value}x',
                  tooltip: 'Playback speed',
                  onOpenChanged: (v) => _showSpeedMenu = v,
                  items: [
                    for (final rate in const [0.5, 1.0, 1.25, 1.5, 2.0])
                      _HudMenuItem(value: rate, label: '${rate}x', selected: (_rate.value - rate).abs() < 0.01),
                  ],
                  onSelected: (rate) => _player.setRate(rate),
                ),
              ] else ...[
                if (!narrow)
                  ZenkaiButton(
                    label: _currentSubtitleLabel(),
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    onPressed: () => _subtitleSheet(context),
                  ),
                if (!narrow) const SizedBox(width: 4),
                ZenkaiButton(
                  label: narrow ? '' : '${src.server} ${src.qualityLabel}',
                  icon: narrow ? Icons.dns_outlined : null,
                  height: 32,
                  padding: narrow ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: () => _switchSourceSheet(context),
                ),
              ],
              const SizedBox(width: 4),
              _PlayerIconButton(
                icon: _desktopFullscreen || _mobileFullscreen || (desktop && _theatre) || landscape ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                tooltip: _desktopFullscreen || _mobileFullscreen ? 'Exit fullscreen (Esc)' : 'Fullscreen (F)',
                onTap: () {
                  if (landscape && !_isDesktopPlatform && !_mobileFullscreen) {
                    setState(() => _drawerOpen = !_drawerOpen);
                  } else {
                    _toggleFullscreen();
                  }
                },
                size: desktop ? 36 : 34,
              ),
              if (desktop && _theatre && !_desktopFullscreen) ...[
                const SizedBox(width: 4),
                _PlayerIconButton(
                  icon: Icons.close_fullscreen_rounded,
                  tooltip: 'Exit distraction-free mode',
                  onTap: () => setState(() {
                    _theatre = false;
                    _drawerOpen = true;
                  }),
                  size: 36,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Below-player strip (desktop)
  // -------------------------------------------------------------------------

  Widget _buildBelowStrip(BuildContext context, {required bool desktop}) {
    final ep = _episode;
    final anime = _details?.anime;
    final total = anime?.episodes;
    final synced = anime?.listEntry?.progress ?? 0;
    final prev = _adjacentEpisode(-1);
    final next = _adjacentEpisode(1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: ZenkaiColors.bgCanvas,
        border: Border(top: BorderSide(color: ZenkaiColors.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ep != null ? 'Episode ${ep.number}: ${ep.title}' : 'Preparing playback...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: ZText.sans, fontSize: 15, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    total != null ? 'AniList Synced ($synced/$total)' : 'AniList Synced',
                    _currentAudio == 'dub' ? 'English (Dub)' : 'Japanese (Sub)',
                    if (_episode != null) _episode!.provider,
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZText.meta.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ZenkaiButton(
            label: 'Previous',
            icon: Icons.arrow_back_rounded,
            height: 38,
            onPressed: prev == null ? null : () => _switchEpisode(prev),
          ),
          const SizedBox(width: 8),
          ZenkaiButton(
            label: 'Mark Watched',
            height: 38,
            onPressed: ep == null ? null : _markWatched,
          ),
          const SizedBox(width: 8),
          ZenkaiButton(
            label: 'Next Episode',
            icon: Icons.arrow_forward_rounded,
            variant: ZenkaiButtonVariant.accent,
            height: 38,
            onPressed: next == null ? null : () => _switchEpisode(next),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Episodes drawer
  // -------------------------------------------------------------------------

  Widget _buildDrawer(BuildContext context, {required bool desktop}) {
    final ep = _episode;
    final filtered = _drawerQuery.trim().isEmpty
        ? _episodes
        : _episodes.where((e) {
            final q = _drawerQuery.trim().toLowerCase();
            return e.title.toLowerCase().contains(q) || e.number.toString().contains(q);
          }).toList();

    return Container(
      width: 340,
      decoration: BoxDecoration(
        color: ZenkaiColors.sidebar(false),
        border: desktop
            ? const Border(left: BorderSide(color: ZenkaiColors.borderSubtle))
            : const Border(left: BorderSide(color: ZenkaiColors.borderSubtle), right: BorderSide(color: ZenkaiColors.borderSubtle)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: ZenkaiColors.borderSubtle)),
            ),
            child: Row(
              children: [
                Text('Episodes (${_episodes.length})', style: ZText.h3().copyWith(fontSize: 16)),
                const Spacer(),
                InkWell(
                  onTap: () => setState(() {
                    _drawerOpen = false;
                    if (!desktop) _mobileFullscreen = true;
                  }),
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close, size: 18, color: ZenkaiColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          if (desktop)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: ZenkaiSearchField(
                controller: _drawerSearch,
                hint: 'Search episodes...',
                height: 36,
                onChanged: (v) => setState(() => _drawerQuery = v),
              ),
            ),
          Expanded(
            child: ListView(
              controller: _drawerController,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
              children: [
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No episodes match your search.', style: TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary)),
                  ),
                for (final e in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: EpisodeCard(
                      number: e.number,
                      title: e.title,
                      imageUrl: e.image,
                      durationLabel: e.durationSeconds != null && e.durationSeconds! > 0 ? '${(e.durationSeconds! / 60).round()}m' : null,
                      active: ep != null && e.number == ep.number,
                      compact: true,
                      onTap: e.number == ep?.number ? () {} : () => _switchEpisode(e),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEpisodeList(BuildContext context, {required bool compact, required bool activeCompact}) {
    final ep = _episode;
    if (_episodes.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        for (final e in _episodes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: EpisodeCard(
              number: e.number,
              title: e.title,
              imageUrl: e.image,
              durationLabel: e.durationSeconds != null && e.durationSeconds! > 0 ? '${(e.durationSeconds! / 60).round()}m' : null,
              active: ep != null && e.number == ep.number,
              compact: true,
              onTap: e.number == ep?.number ? () {} : () => _switchEpisode(e),
            ),
          ),
      ],
    );
  }

  void _scrollDrawerToActive() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_drawerController.hasClients || _episode == null) return;
      final idx = _episodes.indexWhere((e) => e.number == _episode!.number);
      if (idx < 0) return;
      final target = (idx * 76.0 - 120).clamp(0.0, _drawerController.position.maxScrollExtent);
      _drawerController.animateTo(target, duration: const Duration(milliseconds: 200), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _saveCurrentBeforeLeave();
    _hudTimer?.cancel();
    _errorTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _drawerSearch.dispose();
    _drawerController.dispose();
    _position.dispose();
    _duration.dispose();
    _buffered.dispose();
    _playing.dispose();
    _buffering.dispose();
    _volume.dispose();
    _rate.dispose();
    _playerError.dispose();
    unawaited(_player.dispose());
    if (!_isDesktopPlatform) {
      unawaited(SystemChrome.setPreferredOrientations([]));
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Player widgets
// ---------------------------------------------------------------------------

class _PlayerIconButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;
  const _PlayerIconButton({required this.icon, required this.tooltip, this.onTap, this.size = 34});

  @override
  State<_PlayerIconButton> createState() => _PlayerIconButtonState();
}

class _PlayerIconButtonState extends State<_PlayerIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: widget.size,
            height: widget.size,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              color: _hovered ? const Color(0x24FFFFFF) : Colors.transparent,
              borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
            ),
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: widget.size * 0.58,
              color: enabled ? (_hovered ? Colors.white : ZenkaiColors.textPrimary) : ZenkaiColors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

class _Scrubber extends StatefulWidget {
  final ValueNotifier<Duration> position;
  final ValueNotifier<Duration> duration;
  final ValueNotifier<Duration> buffered;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onHover;

  const _Scrubber({
    required this.position,
    required this.duration,
    required this.buffered,
    required this.onSeek,
    required this.onHover,
  });

  @override
  State<_Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<_Scrubber> {
  bool _hovered = false;
  bool _dragging = false;
  double? _dragValue;
  double? _hoverValue;

  void _seekTo(double fraction, double width) {
    final durMs = widget.duration.value.inMilliseconds;
    if (durMs <= 0) return;
    final clamped = fraction.clamp(0.0, 1.0);
    widget.onSeek(Duration(milliseconds: (durMs * clamped).round()));
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() => _hovered = true);
        widget.onHover();
      },
      onExit: (_) => setState(() {
        _hovered = false;
        _hoverValue = null;
      }),
      onHover: (e) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null || box.size.width <= 0) return;
        setState(() => _hoverValue = (e.localPosition.dx / box.size.width).clamp(0.0, 1.0));
      },
      child: LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _seekTo(d.localPosition.dx / width, width),
          onHorizontalDragStart: (d) {
            setState(() {
              _dragging = true;
              _dragValue = (d.localPosition.dx / width).clamp(0.0, 1.0);
            });
          },
          onHorizontalDragUpdate: (d) {
            setState(() => _dragValue = (d.localPosition.dx / width).clamp(0.0, 1.0));
          },
          onHorizontalDragEnd: (_) {
            if (_dragValue != null) _seekTo(_dragValue!, width);
            setState(() {
              _dragging = false;
              _dragValue = null;
            });
          },
          onHorizontalDragCancel: () => setState(() {
            _dragging = false;
            _dragValue = null;
          }),
          child: SizedBox(
            height: 20,
            child: ValueListenableBuilder<Duration>(
              valueListenable: widget.position,
              builder: (context, pos, _) => ValueListenableBuilder<Duration>(
                valueListenable: widget.duration,
                builder: (context, dur, _) => ValueListenableBuilder<Duration>(
                  valueListenable: widget.buffered,
                  builder: (context, buf, _) {
                    final durMs = dur.inMilliseconds;
                    final posFrac = durMs <= 0 ? 0.0 : (pos.inMilliseconds / durMs).clamp(0.0, 1.0);
                    final bufFrac = durMs <= 0 ? 0.0 : (buf.inMilliseconds / durMs).clamp(0.0, 1.0);
                    final shown = _dragging && _dragValue != null ? _dragValue! : posFrac;
                    final trackH = (_hovered || _dragging) ? 6.0 : 4.0;

                    final previewFrac = _dragging ? _dragValue : (_hovered ? _hoverValue : null);
                    final previewText = previewFrac != null && durMs > 0
                        ? formatDuration(Duration(milliseconds: (durMs * previewFrac).round()))
                        : null;

                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: trackH,
                          decoration: BoxDecoration(
                            color: const Color(0x33FFFFFF),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            children: [
                              FractionallySizedBox(
                                widthFactor: bufFrac,
                                child: Container(color: const Color(0x57FFFFFF)),
                              ),
                              FractionallySizedBox(
                                widthFactor: shown,
                                child: Container(color: ZenkaiColors.accentPrimary),
                              ),
                            ],
                          ),
                        ),
                        if (_hovered || _dragging)
                          Positioned(
                            left: (width * shown - 6).clamp(0.0, width - 12),
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            ),
                          ),
                        if (previewText != null)
                          Positioned(
                            left: (width * previewFrac! - 24).clamp(0.0, width - 48),
                            top: -24,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: ZenkaiColors.surfaceModal,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: ZenkaiColors.borderDefault),
                              ),
                              child: Text(previewText, style: ZText.monoStyle.copyWith(fontSize: 10.5)),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _HudMenuItem<T> {
  final T value;
  final String label;
  final bool selected;
  final bool divider;
  const _HudMenuItem({required this.value, required this.label, this.selected = false, this.divider = false});
}

class _HudMenu<T> extends StatelessWidget {
  final String label;
  final String tooltip;
  final List<_HudMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final ValueChanged<bool>? onOpenChanged;
  const _HudMenu({required this.label, required this.tooltip, required this.items, required this.onSelected, this.onOpenChanged});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      color: ZenkaiColors.surfaceModal,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        side: const BorderSide(color: ZenkaiColors.borderDefault),
      ),
      offset: const Offset(0, -8),
      onOpened: () => onOpenChanged?.call(true),
      onCanceled: () => onOpenChanged?.call(false),
      onSelected: (value) {
        onOpenChanged?.call(false);
        onSelected(value);
      },
      itemBuilder: (context) => [
        for (final item in items)
          if (item.divider)
            const PopupMenuDivider(height: 8)
          else
            PopupMenuItem<T>(
              value: item.value,
              height: 36,
              child: Row(
                children: [
                  Icon(
                    item.selected ? Icons.check_rounded : Icons.circle_outlined,
                    size: 14,
                    color: item.selected ? ZenkaiColors.accentPrimary : ZenkaiColors.textTertiary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: ZText.sans,
                        fontSize: 12.5,
                        color: item.selected ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, fontWeight: FontWeight.w500, color: ZenkaiColors.textPrimary),
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _OptionRow({required this.title, this.subtitle, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: selected ? ZenkaiColors.accentSubtle : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? ZenkaiColors.accentBorder : Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 17,
              color: selected ? ZenkaiColors.accentText : ZenkaiColors.textTertiary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: ZText.sans,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: selected ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: ZText.monoStyle.copyWith(fontSize: 10.5, color: ZenkaiColors.textTertiary)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
