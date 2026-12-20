import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:window_manager/legacy.dart';

import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/common.dart';
import '../../state/providers.dart';
import '../../state/ui_state.dart';

bool get _isDesktop => !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

class _NavItem {
  final String route;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  const _NavItem(this.route, this.label, this.icon, this.activeIcon);
}

const _navItems = [
  _NavItem('/', 'Home', Icons.home_outlined, Icons.home_rounded),
  _NavItem('/discover', 'Discover', Icons.search_rounded, Icons.search_rounded),
  _NavItem('/my-anime', 'My Anime', Icons.article_outlined, Icons.article_rounded),
  _NavItem('/continue-watching', 'Continue Watching', Icons.play_circle_outline, Icons.play_circle_rounded),
  _NavItem('/settings', 'Settings', Icons.settings_outlined, Icons.settings_rounded),
];

const _mobileTabs = ['/', '/discover', '/my-anime', '/settings'];

/// Adaptive application shell: desktop titlebar + sidebar, medium rail, and
/// compact mobile top bar + bottom navigation.
class ZenkaiShell extends ConsumerStatefulWidget {
  final String location;
  final Widget child;
  const ZenkaiShell({super.key, required this.location, required this.child});

  @override
  ConsumerState<ZenkaiShell> createState() => _ZenkaiShellState();
}

class _ZenkaiShellState extends ConsumerState<ZenkaiShell> with WindowListener {
  bool _userCollapsed = false;
  bool _navHidden = false;
  bool _maximized = false;
  bool _windowFullscreen = false;
  double _lastScrollY = 0;

  @override
  void initState() {
    super.initState();
    if (_isDesktop) {
      windowManager.addListener(this);
      _syncFullscreen();
    }
  }

  @override
  void dispose() {
    if (_isDesktop) windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _syncFullscreen() async {
    try {
      final value = await windowManager.isFullScreen();
      if (mounted && value != _windowFullscreen) {
        setState(() => _windowFullscreen = value);
      }
    } catch (_) {}
  }

  @override
  void onWindowEnterFullScreen() {
    if (mounted) setState(() => _windowFullscreen = true);
  }

  @override
  void onWindowLeaveFullScreen() {
    if (mounted) setState(() => _windowFullscreen = false);
  }

  bool get _isWatch => widget.location.startsWith('/watch');
  bool get _isDetails => widget.location.startsWith('/anime/');

  void _go(String route) {
    if (widget.location == route) {
      // Tapping the active tab scrolls to top / refreshes nothing.
      return;
    }
    context.go(route);
    setState(() => _navHidden = false);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final y = notification.metrics.pixels;
    if (y > _lastScrollY + 6 && y > 40) {
      if (!_navHidden) setState(() => _navHidden = true);
    } else if (y < _lastScrollY - 6 && _navHidden) {
      setState(() => _navHidden = false);
    }
    _lastScrollY = y;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final oled = ref.watch(settingsProvider.select((s) => s.oledBlack));

    if (width >= 1024 && _isDesktop) {
      return _buildDesktop(context, width, oled);
    }
    if (width >= 600) {
      return _buildMedium(context, width, oled);
    }
    return _buildCompact(context, oled);
  }

  // -------------------------------------------------------------------------
  // Desktop (>= 1024)
  // -------------------------------------------------------------------------

  Widget _buildDesktop(BuildContext context, double width, bool oled) {
    final collapsed = width < 1120 || _userCollapsed;
    final showSidebar = !_isWatch;
    final canvas = ZenkaiColors.canvas(oled);

    return Scaffold(
      backgroundColor: canvas,
      body: Column(
        children: [
          if (!_windowFullscreen)
            _DesktopTitleBar(
              maximized: _maximized,
              onToggleMaximize: () async {
                if (_isDesktop) {
                  await windowManager.maximize();
                  setState(() => _maximized = true);
                }
              },
              onQuickSearch: () {
                ref.read(searchFocusTickProvider.notifier).request();
                if (widget.location != '/discover') context.go('/discover');
              },
            ),
          Expanded(
            child: Row(
              children: [
                if (showSidebar)
                  _Sidebar(
                    location: widget.location,
                    collapsed: collapsed,
                    onToggleCollapse: () => setState(() => _userCollapsed = !_userCollapsed),
                    onSelect: _go,
                  ),
                if (showSidebar)
                  Container(width: 1, color: ZenkaiColors.borderSubtle),
                Expanded(
                  child: _isWatch || _isDetails
                      ? widget.child
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(32, 24, 32, 64),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1520),
                              child: widget.child,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Medium (600 - 1023): navigation rail
  // -------------------------------------------------------------------------

  Widget _buildMedium(BuildContext context, double width, bool oled) {
    final canvas = ZenkaiColors.canvas(oled);
    if (_isWatch) {
      return Scaffold(backgroundColor: ZenkaiColors.bgObsidian, body: widget.child);
    }
    if (_isDetails) {
      return Scaffold(backgroundColor: canvas, body: widget.child);
    }
    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: 72,
              color: ZenkaiColors.sidebar(oled),
              child: Column(
                children: [
                  const SizedBox(height: 14),
                  const ZenkaiMark(size: 24),
                  const SizedBox(height: 18),
                  for (final item in _navItems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Tooltip(
                        message: item.label,
                        child: _RailButton(
                          item: item,
                          active: widget.location == item.route,
                          onTap: () => _go(item.route),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(width: 1, color: ZenkaiColors.borderSubtle),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Compact (< 600): mobile top bar + bottom navigation
  // -------------------------------------------------------------------------

  Widget _buildCompact(BuildContext context, bool oled) {
    final canvas = ZenkaiColors.canvas(oled);
    final hideChrome = _isWatch || _isDetails;
    final showBottom = !hideChrome;

    return Scaffold(
      backgroundColor: _isWatch ? ZenkaiColors.bgObsidian : canvas,
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: Column(
          children: [
            if (!hideChrome)
              _MobileTopBar(
                onSearch: () => _go('/discover'),
                onContinueWatching: () => _go('/continue-watching'),
                onProfile: () => _go('/settings'),
              ),
            Expanded(child: widget.child),
            if (showBottom)
              AnimatedSlide(
                offset: _navHidden ? const Offset(0, 1.05) : Offset.zero,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: _MobileBottomBar(
                  location: widget.location,
                  onSelect: _go,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Desktop title bar
// ---------------------------------------------------------------------------

class _DesktopTitleBar extends StatefulWidget {
  final bool maximized;
  final VoidCallback onToggleMaximize;
  final VoidCallback onQuickSearch;

  const _DesktopTitleBar({
    required this.maximized,
    required this.onToggleMaximize,
    required this.onQuickSearch,
  });

  @override
  State<_DesktopTitleBar> createState() => _DesktopTitleBarState();
}

class _DesktopTitleBarState extends State<_DesktopTitleBar> with WindowListener {
  @override
  void initState() {
    super.initState();
    if (_isDesktop) windowManager.addListener(this);
  }

  @override
  void dispose() {
    if (_isDesktop) windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() {});
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      height: 38,
      decoration: const BoxDecoration(
        color: ZenkaiColors.bgCanvas,
        border: Border(bottom: BorderSide(color: ZenkaiColors.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                if (_isDesktop) windowManager.startDragging();
              },
              onDoubleTap: _toggleMaximize,
              child: Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Row(
                  children: [
                    const ZenkaiMark(size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'ZENKAI',
                      style: TextStyle(
                        fontFamily: ZText.display,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.16 * 13,
                        color: ZenkaiColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _QuickSearchPill(onTap: widget.onQuickSearch),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                if (_isDesktop) windowManager.startDragging();
              },
              onDoubleTap: _toggleMaximize,
            ),
          ),
          _WinButton(
            icon: Icons.remove,
            tooltip: 'Minimize',
            onTap: () {
              if (_isDesktop) windowManager.minimize();
            },
          ),
          _WinButton(
            icon: widget.maximized ? Icons.filter_none : Icons.crop_square,
            tooltip: widget.maximized ? 'Restore' : 'Maximize',
            iconSize: 13,
            onTap: _toggleMaximize,
          ),
          _WinButton(
            icon: Icons.close,
            tooltip: 'Close',
            isClose: true,
            onTap: () {
              if (_isDesktop) windowManager.close();
            },
          ),
        ],
      ),
    );
    return bar;
  }
}

class _QuickSearchPill extends StatefulWidget {
  final VoidCallback onTap;
  const _QuickSearchPill({required this.onTap});

  @override
  State<_QuickSearchPill> createState() => _QuickSearchPillState();
}

class _QuickSearchPillState extends State<_QuickSearchPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Quick search (Ctrl+K)',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            height: 26,
            constraints: const BoxConstraints(minWidth: 260, maxWidth: 320),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: ZenkaiColors.surfaceCard,
              borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
              border: Border.all(color: _hovered ? ZenkaiColors.borderDefault : ZenkaiColors.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    'Search anime, studios, genres...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: ZText.sans,
                      fontSize: 12,
                      color: _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: ZenkaiColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: ZenkaiColors.borderSubtle),
                  ),
                  child: Text('Ctrl+K', style: ZText.monoStyle.copyWith(fontSize: 10.5, color: ZenkaiColors.textTertiary)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WinButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isClose;
  final double iconSize;
  const _WinButton({required this.icon, required this.tooltip, required this.onTap, this.isClose = false, this.iconSize = 15});

  @override
  State<_WinButton> createState() => _WinButtonState();
}

class _WinButtonState extends State<_WinButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: 44,
            height: 38,
            color: _hovered ? (widget.isClose ? const Color(0xFFC42B1C) : ZenkaiColors.surfaceHover) : Colors.transparent,
            alignment: Alignment.center,
            child: Icon(widget.icon, size: widget.iconSize, color: _hovered ? Colors.white : ZenkaiColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Desktop sidebar
// ---------------------------------------------------------------------------

class _Sidebar extends ConsumerWidget {
  final String location;
  final bool collapsed;
  final VoidCallback onToggleCollapse;
  final ValueChanged<String> onSelect;

  const _Sidebar({
    required this.location,
    required this.collapsed,
    required this.onToggleCollapse,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider).value;
    final connected = auth?.isConnected ?? false;
    final oled = ref.watch(settingsProvider.select((s) => s.oledBlack));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: collapsed ? 72 : 220,
      color: ZenkaiColors.sidebar(oled),
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12, vertical: 14),
      child: Column(
        children: [
          for (final item in _navItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _SidebarItem(
                item: item,
                active: location == item.route,
                collapsed: collapsed,
                onTap: () => onSelect(item.route),
              ),
            ),
          const Spacer(),
          Container(height: 1, color: ZenkaiColors.borderSubtle),
          const SizedBox(height: 12),
          _UserPill(
            collapsed: collapsed,
            connected: connected,
            name: connected ? '@${auth!.profile!.name}' : 'Connect AniList',
            avatarUrl: auth?.profile?.avatarUrl,
            onTap: () => onSelect('/settings'),
          ),
          const SizedBox(height: 8),
          _CollapseButton(collapsed: collapsed, onTap: onToggleCollapse),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final _NavItem item;
  final bool active;
  final bool collapsed;
  final VoidCallback onTap;
  const _SidebarItem({required this.item, required this.active, required this.collapsed, required this.onTap});

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 42,
      width: widget.collapsed ? 48 : double.infinity,
      decoration: BoxDecoration(
        color: active ? ZenkaiColors.accentSubtle : (_hovered ? ZenkaiColors.surfaceHover : Colors.transparent),
        borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
      ),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (active)
            Positioned(
              left: 0,
              top: 11,
              bottom: 11,
              child: Container(
                width: 3,
                decoration: const BoxDecoration(
                  color: ZenkaiColors.accentPrimary,
                  borderRadius: BorderRadius.horizontal(right: Radius.circular(3)),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 12),
            child: Row(
              mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                Icon(
                  active ? widget.item.activeIcon : widget.item.icon,
                  size: 20,
                  color: active ? ZenkaiColors.accentPrimary : (_hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary),
                ),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 12),
                  Text(
                    widget.item.label,
                    style: TextStyle(
                      fontFamily: ZText.sans,
                      fontSize: 14,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active || _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return Tooltip(
      message: widget.collapsed ? widget.item.label : '',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: content,
        ),
      ),
    );
  }
}

class _UserPill extends StatefulWidget {
  final bool collapsed;
  final bool connected;
  final String name;
  final String? avatarUrl;
  final VoidCallback onTap;
  const _UserPill({
    required this.collapsed,
    required this.connected,
    required this.name,
    this.avatarUrl,
    required this.onTap,
  });

  @override
  State<_UserPill> createState() => _UserPillState();
}

class _UserPillState extends State<_UserPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    if (widget.collapsed) {
      return Tooltip(
        message: widget.name,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.onTap,
            child: _Avatar(url: widget.avatarUrl, size: 36),
          ),
        ),
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: ZenkaiColors.surfaceCard,
            borderRadius: BorderRadius.circular(ZenkaiRadii.md),
            border: Border.all(color: _hovered ? ZenkaiColors.borderDefault : ZenkaiColors.borderSubtle),
          ),
          child: Row(
            children: [
              _Avatar(url: widget.avatarUrl, size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: ZText.sans,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ZenkaiColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: widget.connected ? ZenkaiColors.success : ZenkaiColors.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            widget.connected ? 'AniList Synced' : 'Not signed in',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: ZText.sans,
                              fontSize: 11,
                              color: ZenkaiColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String? url;
  final double size;
  const _Avatar({required this.url, required this.size});

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: url != null && url!.isNotEmpty
            ? ZenkaiImage(url: url, cacheWidth: 100, fallbackLabel: null, fallbackMarkSize: size * 0.5)
            : Container(
                color: ZenkaiColors.surfaceElevated,
                alignment: Alignment.center,
                child: Icon(Icons.person, size: size * 0.6, color: ZenkaiColors.textSecondary),
              ),
      ),
    );
  }
}

class _CollapseButton extends StatefulWidget {
  final bool collapsed;
  final VoidCallback onTap;
  const _CollapseButton({required this.collapsed, required this.onTap});

  @override
  State<_CollapseButton> createState() => _CollapseButtonState();
}

class _CollapseButtonState extends State<_CollapseButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.collapsed ? 'Expand sidebar' : 'Collapse sidebar',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 34,
            padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 12),
            decoration: BoxDecoration(
              color: _hovered ? ZenkaiColors.surfaceHover : Colors.transparent,
              borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
            ),
            child: Row(
              mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                Icon(
                  widget.collapsed ? Icons.chevron_right : Icons.chevron_left,
                  size: 18,
                  color: _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                ),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 12),
                  Text(
                    'Collapse Rail',
                    style: TextStyle(
                      fontFamily: ZText.sans,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Medium rail button
// ---------------------------------------------------------------------------

class _RailButton extends StatefulWidget {
  final _NavItem item;
  final bool active;
  final VoidCallback onTap;
  const _RailButton({required this.item, required this.active, required this.onTap});

  @override
  State<_RailButton> createState() => _RailButtonState();
}

class _RailButtonState extends State<_RailButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 48,
          height: 44,
          decoration: BoxDecoration(
            color: active ? ZenkaiColors.accentSubtle : (_hovered ? ZenkaiColors.surfaceHover : Colors.transparent),
            borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
          ),
          alignment: Alignment.center,
          child: Icon(
            active ? widget.item.activeIcon : widget.item.icon,
            size: 20,
            color: active ? ZenkaiColors.accentPrimary : (_hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mobile chrome
// ---------------------------------------------------------------------------

class _MobileTopBar extends ConsumerWidget {
  final VoidCallback onSearch;
  final VoidCallback onContinueWatching;
  final VoidCallback onProfile;
  const _MobileTopBar({required this.onSearch, required this.onContinueWatching, required this.onProfile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider).value;
    final hasProgress = ref.watch(continueWatchingProvider).isNotEmpty;
    final oled = ref.watch(settingsProvider.select((s) => s.oledBlack));
    return Container(
      decoration: BoxDecoration(
        color: ZenkaiColors.canvas(oled).withValues(alpha: 0.96),
        border: const Border(bottom: BorderSide(color: ZenkaiColors.borderSubtle)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 54,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const ZenkaiMark(size: 22),
                const SizedBox(width: 8),
                Text(
                  'ZENKAI',
                  style: TextStyle(
                    fontFamily: ZText.display,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.12 * 14,
                    color: ZenkaiColors.textPrimary,
                  ),
                ),
                const Spacer(),
                if (hasProgress) ...[
                  _CircleIconButton(icon: Icons.play_circle_outline_rounded, tooltip: 'Continue Watching', onTap: onContinueWatching),
                  const SizedBox(width: 8),
                ],
                _CircleIconButton(icon: Icons.search_rounded, tooltip: 'Search', onTap: onSearch),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: onProfile,
                  child: _Avatar(url: auth?.profile?.avatarUrl, size: 32),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _CircleIconButton({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ZenkaiButton(
        label: '',
        icon: icon,
        variant: ZenkaiButtonVariant.icon,
        height: 36,
        onPressed: onTap,
        padding: EdgeInsets.zero,
      ),
    );
  }
}

class _MobileBottomBar extends StatelessWidget {
  final String location;
  final ValueChanged<String> onSelect;
  const _MobileBottomBar({required this.location, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF50F1116),
        border: Border(top: BorderSide(color: ZenkaiColors.borderSubtle)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      height: 68 + bottomInset,
      child: Row(
        children: [
          for (final route in _mobileTabs)
            Expanded(
              child: _BottomTab(
                item: _navItems.firstWhere((i) => i.route == route),
                active: location == route,
                onTap: () => onSelect(route),
              ),
            ),
        ],
      ),
    );
  }
}

class _BottomTab extends StatelessWidget {
  final _NavItem item;
  final bool active;
  final VoidCallback onTap;
  const _BottomTab({required this.item, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: active,
      button: true,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              width: 54,
              height: 28,
              decoration: BoxDecoration(
                color: active ? ZenkaiColors.accentSubtle : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Icon(
                active ? item.activeIcon : item.icon,
                size: 20,
                color: active ? ZenkaiColors.accentPrimary : ZenkaiColors.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              style: TextStyle(
                fontFamily: ZText.sans,
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
