import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:window_manager/legacy.dart';

import 'core/theme/zenkai_theme.dart';
import 'core/widgets/common.dart';
import 'features/continue_watching/continue_watching_screen.dart';
import 'features/details/details_screen.dart';
import 'features/discover/discover_screen.dart';
import 'features/home/home_screen.dart';
import 'features/intro/zenkai_intro.dart';
import 'features/my_anime/my_anime_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/zenkai_shell.dart';
import 'features/watch/watch_screen.dart';
import 'state/providers.dart';
import 'state/ui_state.dart';

Page<void> _fadePage(GoRouterState state, Widget child, {bool slideUp = true, LocalKey? pageKey}) {
  final desktop = !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
  return CustomTransitionPage<void>(
    key: pageKey ?? state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 160),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutQuart);
      final isDetails = state.uri.path.startsWith('/anime/');
      if (isDetails && !desktop) {
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      }
      if (isDetails) {
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(begin: 0.985, end: 1.0).animate(curved),
            child: child,
          ),
        );
      }
      return FadeTransition(
        opacity: curved,
        child: slideUp
            ? SlideTransition(
                position: Tween(begin: const Offset(0, 0.008), end: Offset.zero).animate(curved),
                child: child,
              )
            : child,
      );
    },
  );
}

/// Gives each phone or medium-width page its own scroll view so a tall page
/// keeps its height during route transitions and cannot overflow. Desktop
/// widths use the shell scroll view instead.
class _PageScroll extends StatelessWidget {
  final Widget child;
  const _PageScroll({required this.child});

  @override
  Widget build(BuildContext context) {
    final desktop = !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
    if (desktop && MediaQuery.sizeOf(context).width >= 1024) return child;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: child,
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final startup = ref.read(settingsProvider).defaultStartupScreen;
  final initialLocation = switch (startup) {
    'Discover' => '/discover',
    'My Anime' => '/my-anime',
    'Continue Watching' => '/continue-watching',
    _ => '/',
  };
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        builder: (context, state, child) => ZenkaiShell(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) => _fadePage(state, const _PageScroll(child: HomeScreen())),
          ),
          GoRoute(
            path: '/discover',
            pageBuilder: (context, state) => _fadePage(state, const _PageScroll(child: DiscoverScreen())),
          ),
          GoRoute(
            path: '/my-anime',
            pageBuilder: (context, state) => _fadePage(state, const _PageScroll(child: MyAnimeScreen())),
          ),
          GoRoute(
            path: '/continue-watching',
            pageBuilder: (context, state) => _fadePage(state, const _PageScroll(child: ContinueWatchingScreen())),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => _fadePage(state, const _PageScroll(child: SettingsScreen())),
          ),
          GoRoute(
            path: '/anime/:id',
            pageBuilder: (context, state) => _fadePage(
              state,
              DetailsScreen(animeId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0),
              pageKey: ValueKey('anime-${state.pathParameters['id'] ?? ''}'),
            ),
          ),
          GoRoute(
            path: '/watch/:id/:ep',
            pageBuilder: (context, state) => _fadePage(
              state,
              WatchScreen(
                animeId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                episode: int.tryParse(state.pathParameters['ep'] ?? '') ?? 1,
              ),
              slideUp: false,
              pageKey: ValueKey('watch-${state.pathParameters['id'] ?? ''}-${state.pathParameters['ep'] ?? ''}'),
            ),
          ),
        ],
      ),
    ],
  );
});

class ZenkaiApp extends ConsumerStatefulWidget {
  const ZenkaiApp({super.key});

  @override
  ConsumerState<ZenkaiApp> createState() => _ZenkaiAppState();
}

class _ZenkaiAppState extends ConsumerState<ZenkaiApp> {
  bool _showIntro = true;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      _configureWindow();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _startupUpdateCheck());
  }

  Future<void> _configureWindow() async {
    const options = WindowOptions(
      size: Size(1360, 840),
      minimumSize: Size(960, 640),
      center: true,
      backgroundColor: ZenkaiColors.bgObsidian,
      title: 'Zenkai',
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
      skipTaskbar: false,
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.show();
      await windowManager.focus();
      await windowManager.setTitle('Zenkai');
    });
  }

  Future<void> _startupUpdateCheck() async {
    final settings = ref.read(settingsProvider);
    if (!settings.autoCheckUpdates) return;
    final store = ref.read(storeProvider);
    final last = store.prefs.getInt(lastUpdateCheckKey) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    // Check at most once every 12 hours.
    if (now - last < const Duration(hours: 12).inMilliseconds) return;
    try {
      final info = await PackageInfo.fromPlatform();
      final result = await ref.read(updateProvider.notifier).check(currentVersion: info.version);
      await store.prefs.setInt(lastUpdateCheckKey, now);
      if (result.updateAvailable && mounted) {
        final ctx = ref.read(routerProvider).routerDelegate.navigatorKey.currentContext;
        if (ctx != null) {
          ZenkaiToast.show(
            ctx,
            'Zenkai ${result.release?.version} is available. Open Settings › About Zenkai to update.',
            type: ToastType.info,
          );
        }
      }
    } catch (_) {
      // Startup update checks fail silently.
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsProvider);
    final theme = buildZenkaiTheme();

    return MaterialApp.router(
      title: 'Zenkai',
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: router,
      builder: (context, child) {
        final reduce = settings.reducedMotion || MediaQuery.disableAnimationsOf(context);
        final data = MediaQuery.of(context).copyWith(disableAnimations: reduce);
        return Theme(
          data: theme,
          child: MediaQuery(
            data: data,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
                  ref.read(searchFocusTickProvider.notifier).request();
                  if (router.routeInformationProvider.value.uri.path != '/discover') {
                    router.go('/discover');
                  }
                },
                const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
                  ref.read(searchFocusTickProvider.notifier).request();
                  if (router.routeInformationProvider.value.uri.path != '/discover') {
                    router.go('/discover');
                  }
                },
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Focus(autofocus: true, child: child ?? const SizedBox.shrink()),
                  if (_showIntro)
                    Positioned.fill(
                      child: ZenkaiIntro(
                        reducedMotion: reduce,
                        onFinished: () {
                          if (mounted) setState(() => _showIntro = false);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
