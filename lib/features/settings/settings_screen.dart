import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/api/anilist_client.dart';
import '../../data/models/models.dart';
import '../../services/updater.dart';
import '../../state/providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _endpointController = TextEditingController();
  final _clientIdController = TextEditingController();
  final _tokenController = TextEditingController();
  final _appearanceKey = GlobalKey();
  final _playbackKey = GlobalKey();
  final _subtitlesKey = GlobalKey();
  final _applicationKey = GlobalKey();
  final _accountKey = GlobalKey();
  final _aboutKey = GlobalKey();

  String? _endpointStatus;
  bool _endpointOk = false;
  bool _testingEndpoint = false;
  bool _connecting = false;
  String _version = '';
  String _cacheLabel = '';

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _endpointController.text = settings.anibridgeEndpoint;
    _clientIdController.text = settings.anilistClientId;
    _refreshCacheLabel();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _version = info.version);
    });
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _clientIdController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _refreshCacheLabel() {
    final store = ref.read(storeProvider);
    final bytes = store.cacheSizeBytes();
    final imageBytes = PaintingBinding.instance.imageCache.currentSizeBytes;
    final total = bytes + imageBytes;
    _cacheLabel = total <= 0 ? '0 KB stored locally' : '${formatBytes(total)} stored locally';
  }

  Future<void> _testEndpoint() async {
    final endpoint = _endpointController.text.trim();
    if (endpoint.isEmpty || !endpoint.startsWith('http')) {
      setState(() {
        _endpointOk = false;
        _endpointStatus = 'Enter a valid http(s) URL.';
      });
      return;
    }
    setState(() {
      _testingEndpoint = true;
      _endpointStatus = 'Testing...';
    });
    // Apply the endpoint so the client is rebuilt with it.
    ref.read(settingsProvider.notifier).setAnibridgeEndpoint(endpoint);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    try {
      final ms = await ref.read(anibridgeClientProvider).testConnection();
      if (mounted) {
        setState(() {
          _endpointOk = true;
          _endpointStatus = 'Connected • $ms ms';
          _testingEndpoint = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _endpointOk = false;
          _endpointStatus = e.toString().replaceFirst('AniBridgeException: ', '');
          _testingEndpoint = false;
        });
      }
    }
  }

  Future<void> _clearCache() async {
    await ref.read(storeProvider).clearCache();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (mounted) {
      setState(_refreshCacheLabel);
      ZenkaiToast.show(context, 'Image and metadata cache cleared');
    }
  }

  Future<void> _connectAniList(String token) async {
    setState(() => _connecting = true);
    try {
      await ref.read(authProvider.notifier).connect(token);
      _tokenController.clear();
      if (mounted) {
        setState(() => _connecting = false);
        ZenkaiToast.show(context, 'Connected to AniList as @${ref.read(authProvider).value?.profile?.name ?? ''}');
        ref.invalidate(myAnimeProvider);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _connecting = false);
        final msg = e.toString().replaceFirst('AniListException: ', '');
        ZenkaiToast.show(context, msg, type: ToastType.error);
      }
    }
  }

  Future<void> _openAniListAuthorize() async {
    final clientId = _clientIdController.text.trim();
    if (clientId.isEmpty) {
      ZenkaiToast.show(context, 'Enter your AniList API Client ID first.', type: ToastType.error);
      return;
    }
    ref.read(settingsProvider.notifier).setAnilistClientId(clientId);
    final uri = Uri.parse(
      '${AniListClient.authorizeUrl}?client_id=$clientId&response_type=token',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ZenkaiToast.show(context, 'Could not open your browser. Visit anilist.co/api/v2/oauth/authorize manually.', type: ToastType.error);
    } else if (mounted) {
      ZenkaiToast.show(context, 'Authorize Zenkai in your browser, then paste the token below.', type: ToastType.info);
    }
  }

  Future<void> _disconnectAniList() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ConfirmDialog(
        title: 'Disconnect AniList Account?',
        body: 'Your local playback preferences remain intact, but My Anime lists and automatic episode sync will pause until you sign in again.',
        confirmLabel: 'Disconnect',
        destructive: true,
        onConfirm: () => Navigator.of(ctx).pop(true),
        onCancel: () => Navigator.of(ctx).pop(false),
      ),
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).disconnect();
      if (mounted) ZenkaiToast.show(context, 'Disconnected from AniList');
    }
  }

  void _scrollTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic, alignment: 0.05);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = isCompact(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final authAsync = ref.watch(authProvider);
    final auth = authAsync.value;
    final updateState = ref.watch(updateProvider);

    final sections = <_SectionSpec>[
      _SectionSpec('Appearance', _appearanceKey, _appearance(settings, notifier)),
      _SectionSpec('Playback', _playbackKey, _playback(settings, notifier)),
      _SectionSpec('Subtitles', _subtitlesKey, _subtitles(settings, notifier)),
      _SectionSpec('Application', _applicationKey, _application(settings, notifier)),
      _SectionSpec('AniList Account', _accountKey, _account(authAsync, auth, settings, notifier)),
      _SectionSpec('About Zenkai', _aboutKey, _about(settings, updateState)),
    ];

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text('Settings', style: ZText.h1(compact: true)),
          ),
          for (final s in sections)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 8),
                    child: Text(s.title, style: ZText.h3().copyWith(fontSize: 15)),
                  ),
                  s.child,
                ],
              ),
            ),
          const SizedBox(height: 28),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Settings', style: ZText.h1()),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 200,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final s in sections)
                    _RailLink(label: s.title, onTap: () => _scrollTo(s.key)),
                ],
              ),
            ),
            const SizedBox(width: 32),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final s in sections)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          key: s.key,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 2, bottom: 10),
                              child: Text(s.title, style: ZText.h3().copyWith(fontSize: 16)),
                            ),
                            s.child,
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // Sections
  // -------------------------------------------------------------------------

  Widget _appearance(AppSettings s, SettingsNotifier n) {
    return _SettingsCard(children: [
      _SettingsRow(
        title: 'Theme Surface',
        subtitle: 'Obsidian Dark (#0B0C0F) or Pure OLED Black (#000000)',
        trailing: _SegmentedChoice(
          values: const ['Obsidian', 'OLED'],
          selected: s.oledBlack ? 'OLED' : 'Obsidian',
          onSelect: (v) => n.setOled(v == 'OLED'),
        ),
      ),
      _SettingsRow(
        title: 'Card Density',
        subtitle: 'Comfortable gives cards more breathing room',
        trailing: _SegmentedChoice(
          values: const ['Comfortable', 'Compact'],
          selected: s.compactDensity ? 'Compact' : 'Comfortable',
          onSelect: (v) => n.setCompactDensity(v == 'Compact'),
        ),
      ),
      _SettingsRow(
        title: 'Reduced Motion',
        subtitle: 'Minimize hover zooms and panel transitions',
        trailing: _ZSwitch(value: s.reducedMotion, onChanged: n.setReducedMotion),
      ),
    ]);
  }

  Widget _playback(AppSettings s, SettingsNotifier n) {
    return _SettingsCard(children: [
      _SettingsRow(
        title: 'Default Stream Quality',
        subtitle: 'Preferred AniBridge stream resolution when available',
        trailing: _SegmentedChoice(
          values: const ['Auto', '1080p', '720p', '480p'],
          selected: s.defaultQuality,
          onSelect: n.setDefaultQuality,
        ),
      ),
      _SettingsRow(
        title: 'Auto-Play Next Episode',
        subtitle: 'Automatically advance when an episode finishes',
        trailing: _ZSwitch(value: s.autoPlayNext, onChanged: n.setAutoPlayNext),
      ),
      _SettingsRow(
        title: 'Skip Intro / Outro Button',
        subtitle: 'Uses AniBridge intro/outro timestamps when available',
        badge: 'ANIBRIDGE',
        badgeColor: ZenkaiColors.success,
        trailing: _ZSwitch(value: s.skipIntroPrompt, onChanged: n.setSkipIntro),
      ),
      _SettingsRow(
        title: 'Hardware Video Decoding',
        subtitle: 'Use native GPU decoding on Windows and Android',
        trailing: _ZSwitch(value: s.hardwareDecoding, onChanged: n.setHardwareDecoding),
      ),
    ]);
  }

  Widget _subtitles(AppSettings s, SettingsNotifier n) {
    return _SettingsCard(children: [
      _SettingsRow(
        title: 'Preferred Subtitle Language',
        subtitle: 'Applied when the provider exposes soft subtitle tracks',
        trailing: _SegmentedChoice(
          values: const ['English', 'Japanese', 'Off'],
          selected: s.preferredSubtitle,
          onSelect: n.setPreferredSubtitle,
        ),
      ),
      _SettingsRow(
        title: 'Subtitle Font Size',
        subtitle: 'Size for rendered soft subtitle overlays',
        trailing: _SegmentedChoice(
          values: const ['Small', 'Medium', 'Large'],
          selected: s.subtitleSize,
          onSelect: n.setSubtitleSize,
        ),
      ),
      _SettingsRow(
        title: 'Subtitle Background',
        subtitle: 'Background behind rendered subtitle text',
        trailing: _SegmentedChoice(
          values: const ['None', 'Scrim', 'Solid'],
          selected: s.subtitleBackground,
          onSelect: n.setSubtitleBackground,
        ),
      ),
    ]);
  }

  Widget _application(AppSettings s, SettingsNotifier n) {
    return Column(
      children: [
        _SettingsCard(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AniBridge API Endpoint', style: TextStyle(fontFamily: ZText.sans, fontSize: 14, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary)),
                const SizedBox(height: 3),
                const Text('Streaming backend URL. Use the official endpoint or your own deployment.', style: TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textSecondary)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _TextInput(controller: _endpointController, hint: 'https://anibridge.anshsingh411k.workers.dev'),
                    ),
                    const SizedBox(width: 10),
                    ZenkaiButton(
                      label: _testingEndpoint ? 'Testing...' : 'Test',
                      height: 40,
                      onPressed: _testingEndpoint ? null : _testEndpoint,
                    ),
                    const SizedBox(width: 8),
                    ZenkaiButton(
                      label: 'Save',
                      variant: ZenkaiButtonVariant.accent,
                      height: 40,
                      onPressed: () {
                        n.setAnibridgeEndpoint(_endpointController.text.trim());
                        ZenkaiToast.show(context, 'AniBridge endpoint saved');
                      },
                    ),
                  ],
                ),
                if (_endpointStatus != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _endpointStatus!,
                    style: TextStyle(
                      fontFamily: ZText.mono,
                      fontSize: 12,
                      color: _endpointOk ? ZenkaiColors.success : ZenkaiColors.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ]),
        const SizedBox(height: 14),
        _SettingsCard(children: [
          _SettingsRow(
            title: 'Default Startup Screen',
            subtitle: 'Applied the next time Zenkai starts',
            trailing: _SegmentedChoice(
              values: const ['Home', 'Discover', 'My Anime', 'Continue Watching'],
              selected: s.defaultStartupScreen,
              onSelect: n.setDefaultStartup,
            ),
          ),
          _SettingsRow(
            title: 'Automatic Update Checks',
            subtitle: 'Check GitHub Releases at startup (at most every 12 hours)',
            trailing: _ZSwitch(value: s.autoCheckUpdates, onChanged: n.setAutoCheckUpdates),
          ),
          _SettingsRow(
            title: 'Show Adult (18+) Content',
            subtitle: 'Include adult-rated anime in Home feeds and Discover. Off by default.',
            trailing: _ZSwitch(value: s.showAdultContent, onChanged: n.setShowAdultContent),
          ),
          _SettingsRow(
            title: 'Image & Metadata Cache',
            subtitle: _cacheLabel,
            trailing: ZenkaiButton(
              label: 'Clear Cache',
              height: 36,
              onPressed: _clearCache,
            ),
          ),
        ]),
      ],
    );
  }

  Widget _account(AsyncValue<AuthState> authAsync, AuthState? auth, AppSettings s, SettingsNotifier n) {
    final compact = isCompact(context);
    final connected = auth?.isConnected ?? false;
    if (connected) {
      final syncButton = ZenkaiButton(
        label: 'Sync Now',
        height: 36,
        onPressed: () {
          ref.invalidate(myAnimeProvider);
          ref.read(authProvider.notifier).refresh();
          ZenkaiToast.show(context, 'AniList lists refreshed');
        },
      );
      return _SettingsCard(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipOval(
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: ZenkaiImage(url: auth!.profile!.avatarUrl, cacheWidth: 140, fallbackLabel: null, fallbackMarkSize: 20),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '@${auth.profile!.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ZText.cardTitle().copyWith(fontSize: 15),
                              ),
                              const SizedBox(height: 3),
                              const Row(
                                children: [
                                  Icon(Icons.verified_user_outlined, size: 13, color: ZenkaiColors.success),
                                  SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      'Token active • Synced with AniList',
                                      style: TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textSecondary),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    syncButton,
                  ],
                )
              : Row(
                  children: [
                    ClipOval(
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: ZenkaiImage(url: auth!.profile!.avatarUrl, cacheWidth: 140, fallbackLabel: null, fallbackMarkSize: 20),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('@${auth.profile!.name}', style: ZText.cardTitle().copyWith(fontSize: 15)),
                          const SizedBox(height: 3),
                          const Row(
                            children: [
                              Icon(Icons.verified_user_outlined, size: 13, color: ZenkaiColors.success),
                              SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Token active • Synced with AniList',
                                  style: TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    syncButton,
                  ],
                ),
        ),
        _SettingsRow(
          title: 'Auto-sync episode progress',
          subtitle: 'Update AniList progress when playback reaches 80% of an episode',
          trailing: _ZSwitch(value: s.autoSyncProgress, onChanged: n.setAutoSync),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Row(
            children: [
              ZenkaiButton(
                label: 'Disconnect Account',
                variant: ZenkaiButtonVariant.destructive,
                height: 38,
                onPressed: _disconnectAniList,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Local watch history and Continue Watching stay on this device after disconnecting.',
                  style: TextStyle(fontFamily: ZText.sans, fontSize: 12, color: ZenkaiColors.textTertiary),
                ),
              ),
            ],
          ),
        ),
      ]);
    }

    return _SettingsCard(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Connect AniList Account', style: TextStyle(fontFamily: ZText.sans, fontSize: 14, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary)),
            const SizedBox(height: 4),
            const Text(
              'Zenkai signs in directly with AniList OAuth. Create an AniList API client with the redirect URL below, paste its Client ID, open the authorization page, then paste the access token AniList shows.',
              style: TextStyle(fontFamily: ZText.sans, fontSize: 12.5, height: 1.5, color: ZenkaiColors.textSecondary),
            ),
            const SizedBox(height: 6),
            if (compact)
              Row(
                children: [
                  const Text('Redirect URL:', style: TextStyle(fontFamily: ZText.sans, fontSize: 12, color: ZenkaiColors.textTertiary)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => copyText(context, AniListClient.pinRedirect, label: 'Redirect URL copied'),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.copy_rounded, size: 14, color: ZenkaiColors.textTertiary),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  const Text('Redirect URL: ', style: TextStyle(fontFamily: ZText.sans, fontSize: 12, color: ZenkaiColors.textTertiary)),
                  Flexible(
                    child: Text(
                      AniListClient.pinRedirect,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => copyText(context, AniListClient.pinRedirect, label: 'Redirect URL copied'),
                    child: const Icon(Icons.copy_rounded, size: 14, color: ZenkaiColors.textTertiary),
                  ),
                ],
              ),
            if (compact) ...[
              const SizedBox(height: 2),
              Text(AniListClient.pinRedirect, style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textSecondary)),
            ],
            const SizedBox(height: 14),
            _FieldLabel('AniList API Client ID'),
            const SizedBox(height: 6),
            if (compact) ...[
              _TextInput(controller: _clientIdController, hint: 'e.g. 12345'),
              const SizedBox(height: 8),
              ZenkaiButton(
                label: 'Open AniList Authorization',
                icon: Icons.open_in_new_rounded,
                height: 40,
                expanded: true,
                onPressed: _openAniListAuthorize,
              ),
            ] else
              Row(
                children: [
                  Expanded(child: _TextInput(controller: _clientIdController, hint: 'e.g. 12345')),
                  const SizedBox(width: 10),
                  ZenkaiButton(
                    label: 'Open AniList Authorization',
                    icon: Icons.open_in_new_rounded,
                    height: 40,
                    onPressed: _openAniListAuthorize,
                  ),
                ],
              ),
            const SizedBox(height: 16),
            _FieldLabel('Access Token'),
            const SizedBox(height: 6),
            if (compact) ...[
              _TextInput(
                controller: _tokenController,
                hint: 'Paste the AniList access token here',
                obscure: true,
              ),
              const SizedBox(height: 8),
              ZenkaiButton(
                label: _connecting ? 'Connecting...' : 'Connect',
                variant: ZenkaiButtonVariant.accent,
                height: 40,
                expanded: true,
                onPressed: _connecting ? null : () => _connectAniList(_tokenController.text),
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: _TextInput(
                      controller: _tokenController,
                      hint: 'Paste the AniList access token here',
                      obscure: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  ZenkaiButton(
                    label: _connecting ? 'Connecting...' : 'Connect',
                    variant: ZenkaiButtonVariant.accent,
                    height: 40,
                    onPressed: _connecting ? null : () => _connectAniList(_tokenController.text),
                  ),
                ],
              ),
            if (auth?.warning != null) ...[
              const SizedBox(height: 8),
              Text(auth!.warning!, style: const TextStyle(fontFamily: ZText.sans, fontSize: 12, color: ZenkaiColors.warning)),
            ],
          ],
        ),
      ),
    ]);
  }

  Widget _about(AppSettings s, UpdateCheckResult? updateState) {
    return Column(
      children: [
        _SettingsCard(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            child: Column(
              children: [
                SvgPicture.asset('assets/icons/zenkai-logo-stacked-dark.svg', height: 92),
                const SizedBox(height: 10),
                Text(
                  'Version ${_version.isEmpty ? '—' : 'v$_version'}',
                  style: ZText.monoStyle.copyWith(fontSize: 12.5, color: ZenkaiColors.textSecondary),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Anime, without the clutter.',
                  style: TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  kIsWeb ? 'Flutter' : 'Flutter • ${Platform.isWindows ? 'Windows' : Platform.isAndroid ? 'Android' : Platform.operatingSystem}',
                  style: ZText.meta.copyWith(fontSize: 12, color: ZenkaiColors.textTertiary),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ZenkaiButton(
                      label: 'Check for Updates',
                      icon: Icons.system_update_alt_rounded,
                      variant: ZenkaiButtonVariant.accent,
                      height: 40,
                      onPressed: _version.isEmpty ? null : () => _showUpdateDialog(),
                    ),
                    ZenkaiButton(
                      label: 'Open Source Licenses',
                      height: 40,
                      onPressed: () => showLicensePage(
                        context: context,
                        applicationName: 'Zenkai',
                        applicationVersion: _version,
                        applicationLegalese: 'Powered by AniBridge & AniList',
                      ),
                    ),
                  ],
                ),
                if (updateState != null && !updateState.updateAvailable) ...[
                  const SizedBox(height: 10),
                  Text(
                    updateState.message ?? 'You are on the latest version.',
                    style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.success),
                  ),
                ] else if (updateState != null && updateState.updateAvailable) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Update ${updateState.release?.version} is available',
                    style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.warning),
                  ),
                ],
              ],
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _SettingsCard(children: [
          _SettingsRow(
            title: 'GitHub Releases',
            subtitle: 'github.com/CodeWithAN5H/Zenkai/releases',
            trailing: ZenkaiButton(
              label: 'Open Releases',
              height: 36,
              onPressed: () => launchUrl(Uri.parse('https://github.com/CodeWithAN5H/Zenkai/releases'), mode: LaunchMode.externalApplication),
            ),
          ),
        ]),
      ],
    );
  }

  void _showUpdateDialog() {
    showDialog<void>(
      context: context,
      barrierColor: const Color(0xB807080A),
      builder: (ctx) => _UpdateDialog(currentVersion: _version),
    );
  }
}

class _SectionSpec {
  final String title;
  final GlobalKey key;
  final Widget child;
  _SectionSpec(this.title, this.key, this.child);
}

// ---------------------------------------------------------------------------
// Update dialog
// ---------------------------------------------------------------------------

class _UpdateDialog extends ConsumerStatefulWidget {
  final String currentVersion;
  const _UpdateDialog({required this.currentVersion});

  @override
  ConsumerState<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<_UpdateDialog> {
  bool _checking = true;
  UpdateCheckResult? _result;
  String? _error;

  bool _downloading = false;
  bool _installing = false;
  double? _progress;
  int _received = 0;
  int? _total;
  String? _installMessage;
  String? _installError;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ref.read(updateProvider.notifier).check(currentVersion: widget.currentVersion);
      if (mounted) {
        setState(() {
          _result = result;
          _checking = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('UpdateCheckException: ', '');
          _checking = false;
        });
      }
    }
  }

  Future<void> _downloadAndInstall(ReleaseInfo release) async {
    setState(() {
      _downloading = true;
      _progress = null;
      _received = 0;
      _total = null;
      _installError = null;
      _installMessage = null;
    });
    try {
      final file = await UpdateService.download(
        release,
        onProgress: (received, total) {
          if (mounted) {
            setState(() {
              _received = received;
              _total = total;
              _progress = (total != null && total > 0) ? received / total : null;
            });
          }
        },
      );
      if (mounted) setState(() => _installing = true);
      final message = await UpdateService.install(release, file);
      if (mounted) {
        setState(() {
          _downloading = false;
          _installing = false;
          _installMessage = message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _installing = false;
          _installError = e.toString().replaceFirst('UpdateInstallException: ', '').replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final release = _result?.release;
    final available = _result?.updateAvailable ?? false;

    Widget content;
    if (_checking) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: ZenkaiColors.accentPrimary)),
          SizedBox(height: 16),
          Text('Checking GitHub Releases...', style: TextStyle(fontFamily: ZText.sans, fontSize: 13.5, color: ZenkaiColors.textSecondary)),
        ],
      );
    } else if (_error != null) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.cloud_off_outlined, size: 20, color: ZenkaiColors.error),
              SizedBox(width: 8),
              Text('Update check failed', style: TextStyle(fontFamily: ZText.display, fontSize: 16, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary)),
            ],
          ),
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, color: ZenkaiColors.textSecondary, height: 1.5)),
        ],
      );
    } else if (!available) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: ZenkaiColors.successBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x5934C77B))),
            child: const Icon(Icons.check_rounded, color: ZenkaiColors.success, size: 26),
          ),
          const SizedBox(height: 14),
          const Text('Zenkai is up to date', style: TextStyle(fontFamily: ZText.display, fontSize: 17, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary)),
          const SizedBox(height: 6),
          Text(
            _result?.message ?? 'You are running the latest version.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, color: ZenkaiColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 8),
          Text('Installed: v${widget.currentVersion}', style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.textTertiary)),
        ],
      );
    } else if (release != null) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: ZenkaiColors.accentSubtle, borderRadius: BorderRadius.circular(10), border: Border.all(color: ZenkaiColors.accentBorder)),
                child: const Icon(Icons.system_update_alt_rounded, color: ZenkaiColors.accentText, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Update available', style: ZText.h3().copyWith(fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(
                      'v${release.version}  •  Installed v${widget.currentVersion}',
                      style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (release.notes.trim().isNotEmpty)
            Container(
              width: double.maxFinite,
              constraints: const BoxConstraints(maxHeight: 190),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: ZenkaiColors.surfaceCard, borderRadius: BorderRadius.circular(8), border: Border.all(color: ZenkaiColors.borderSubtle)),
              child: SingleChildScrollView(
                child: Text(
                  release.notes.trim(),
                  style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, height: 1.5, color: ZenkaiColors.textSecondary),
                ),
              ),
            ),
          if (release.assetName != null) ...[
            const SizedBox(height: 10),
            Text(
              '${release.assetName}${release.assetSizeBytes != null ? ' • ${formatBytes(release.assetSizeBytes)}' : ''}',
              style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textTertiary),
            ),
          ] else ...[
            const SizedBox(height: 10),
            const Text(
              'No downloadable asset exists for this platform in the latest release.',
              style: TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.warning),
            ),
          ],
          if (_downloading || _installing) ...[
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: _installing ? null : _progress,
              minHeight: 4,
              backgroundColor: ZenkaiColors.surfaceElevated,
              color: ZenkaiColors.accentPrimary,
            ),
            const SizedBox(height: 8),
            Text(
              _installing
                  ? 'Opening package installer...'
                  : _progress != null
                      ? 'Downloading... ${(_progress! * 100).toStringAsFixed(0)}% (${formatBytes(_received)} / ${formatBytes(_total)})'
                      : 'Downloading... ${formatBytes(_received)}',
              style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textSecondary),
            ),
          ],
          if (_installMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: ZenkaiColors.successBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0x4034C77B))),
              child: Text(_installMessage!, style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, height: 1.45, color: ZenkaiColors.textPrimary)),
            ),
          ],
          if (_installError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: ZenkaiColors.errorBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0x59E55353))),
              child: Text(_installError!, style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, height: 1.45, color: ZenkaiColors.accentText)),
            ),
          ],
        ],
      );
    } else {
      content = const SizedBox.shrink();
    }

    return Dialog(
      backgroundColor: ZenkaiColors.surfaceModal,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
        side: const BorderSide(color: ZenkaiColors.borderDefault),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(child: SingleChildScrollView(child: content)),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (!_downloading && !_installing)
                    ZenkaiButton(
                      label: (_checking || _error != null) ? 'Cancel' : 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  if (!_checking && !_downloading && !_installing && available && release?.assetUrl != null)
                    ZenkaiButton(
                      label: _installMessage != null ? 'Download Again' : 'Download & Install Update',
                      variant: ZenkaiButtonVariant.accent,
                      onPressed: () => _downloadAndInstall(release!),
                    ),
                  if (!_checking && _error != null)
                    ZenkaiButton(
                      label: 'Retry',
                      variant: ZenkaiButtonVariant.accent,
                      onPressed: _check,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Reusable settings widgets
// ---------------------------------------------------------------------------

class _RailLink extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _RailLink({required this.label, required this.onTap});

  @override
  State<_RailLink> createState() => _RailLinkState();
}

class _RailLinkState extends State<_RailLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Text(
            widget.label,
            style: TextStyle(
              fontFamily: ZText.sans,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceCard,
        borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
        border: Border.all(color: ZenkaiColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const Divider(height: 1, thickness: 1, color: ZenkaiColors.borderSubtle),
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget trailing;
  final String? badge;
  final Color? badgeColor;
  const _SettingsRow({required this.title, required this.subtitle, required this.trailing, this.badge, this.badgeColor});

  @override
  Widget build(BuildContext context) {
    final compact = isCompact(context);
    final titleWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            title,
            style: const TextStyle(fontFamily: ZText.sans, fontSize: 14, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: (badgeColor ?? ZenkaiColors.warning).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: (badgeColor ?? ZenkaiColors.warning).withValues(alpha: 0.3)),
            ),
            child: Text(
              badge!,
              style: ZText.monoStyle.copyWith(fontSize: 9.5, color: badgeColor ?? ZenkaiColors.warning),
            ),
          ),
        ],
      ],
    );
    final textCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        titleWidget,
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textSecondary, height: 1.4)),
      ],
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: compact ? 14 : 16),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                textCol,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: trailing),
              ],
            )
          : Row(
              children: [
                Expanded(child: textCol),
                const SizedBox(width: 20),
                trailing,
              ],
            ),
    );
  }
}

class _ZSwitch extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _ZSwitch({required this.value, required this.onChanged});

  @override
  State<_ZSwitch> createState() => _ZSwitchState();
}

class _ZSwitchState extends State<_ZSwitch> {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: widget.value,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onChanged(!widget.value),
        child: SizedBox(
          width: 42,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              width: 42,
              height: 24,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: widget.value ? ZenkaiColors.accentPrimary : ZenkaiColors.surfaceElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: widget.value ? ZenkaiColors.accentPrimary : ZenkaiColors.borderDefault),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                alignment: widget.value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: widget.value ? Colors.white : ZenkaiColors.textSecondary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentedChoice extends StatelessWidget {
  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelect;
  const _SegmentedChoice({required this.values, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final compact = isCompact(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ZenkaiColors.bgCanvas,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: ZenkaiColors.borderSubtle),
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final v in values)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                height: compact ? 36 : 30,
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 11),
                decoration: BoxDecoration(
                  color: v == selected ? ZenkaiColors.surfaceElevated : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    v,
                    style: TextStyle(
                      fontFamily: ZText.sans,
                      fontSize: 12.5,
                      fontWeight: v == selected ? FontWeight.w600 : FontWeight.w500,
                      color: v == selected ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TextInput extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool obscure;
  const _TextInput({required this.controller, required this.hint, this.obscure = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceElevated,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: ZenkaiColors.borderDefault),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        obscureText: obscure,
        cursorColor: ZenkaiColors.accentPrimary,
        style: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, color: ZenkaiColors.textPrimary),
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: hint,
          hintStyle: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, color: ZenkaiColors.textTertiary),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, fontWeight: FontWeight.w500, color: ZenkaiColors.textSecondary),
    );
  }
}

class _ConfirmDialog extends StatelessWidget {
  final String title;
  final String body;
  final String confirmLabel;
  final bool destructive;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _ConfirmDialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    this.destructive = false,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: ZenkaiColors.surfaceModal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
        side: const BorderSide(color: ZenkaiColors.borderDefault),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ZText.h3().copyWith(fontSize: 18)),
              const SizedBox(height: 8),
              Text(body, style: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, height: 1.5, color: ZenkaiColors.textSecondary)),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ZenkaiButton(label: 'Cancel', onPressed: onCancel),
                  const SizedBox(width: 10),
                  ZenkaiButton(
                    label: confirmLabel,
                    variant: destructive ? ZenkaiButtonVariant.destructive : ZenkaiButtonVariant.accent,
                    onPressed: onConfirm,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
