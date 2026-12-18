import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/zenkai_theme.dart';

// ---------------------------------------------------------------------------
// Layout helpers
// ---------------------------------------------------------------------------

bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

/// True when the user prefers reduced motion (OS setting or app setting).
bool prefersReducedMotion(BuildContext context, {bool appSetting = false}) {
  if (appSetting) return true;
  return MediaQuery.disableAnimationsOf(context);
}

// ---------------------------------------------------------------------------
// Logo mark
// ---------------------------------------------------------------------------

/// The Blade-Z mark. [color] forces a monochrome version.
class ZenkaiMark extends StatelessWidget {
  final double size;
  final bool monochrome;
  const ZenkaiMark({super.key, this.size = 22, this.monochrome = false});

  @override
  Widget build(BuildContext context) {
    if (!monochrome) {
      return SvgPicture.asset('assets/icons/zenkai-mark-color.svg', width: size, height: size);
    }
    return SvgPicture.asset('assets/icons/zenkai-mark-mono-light.svg', width: size, height: size);
  }
}

class ZenkaiWordmark extends StatelessWidget {
  final double fontSize;
  final bool dark;
  const ZenkaiWordmark({super.key, this.fontSize = 14, this.dark = true});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ZenkaiMark(size: fontSize * 1.5),
        SizedBox(width: fontSize * 0.55),
        Text(
          'ZENKAI',
          style: TextStyle(
            fontFamily: ZText.display,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.14 * fontSize,
            color: dark ? ZenkaiColors.textPrimary : const Color(0xFF111318),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Hover wrapper
// ---------------------------------------------------------------------------

class HoverBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, bool hovered) builder;
  final MouseCursor cursor;
  const HoverBuilder({super.key, required this.builder, this.cursor = SystemMouseCursors.click});

  @override
  State<HoverBuilder> createState() => _HoverBuilderState();
}

class _HoverBuilderState extends State<HoverBuilder> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.cursor,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: widget.builder(context, _hovered),
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

enum ZenkaiButtonVariant { primaryLight, accent, secondary, ghost, destructive, icon }

class ZenkaiButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Widget? leading;
  final VoidCallback? onPressed;
  final ZenkaiButtonVariant variant;
  final double height;
  final bool expanded;
  final EdgeInsets? padding;
  final String? tooltip;
  final bool active;

  const ZenkaiButton({
    super.key,
    required this.label,
    this.icon,
    this.leading,
    this.onPressed,
    this.variant = ZenkaiButtonVariant.secondary,
    this.height = 40,
    this.expanded = false,
    this.padding,
    this.tooltip,
    this.active = false,
  });

  @override
  State<ZenkaiButton> createState() => _ZenkaiButtonState();
}

class _ZenkaiButtonState extends State<ZenkaiButton> {
  bool _hovered = false;
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final v = widget.variant;

    Color bg;
    Color fg;
    Border? border;
    switch (v) {
      case ZenkaiButtonVariant.primaryLight:
        bg = _hovered ? Colors.white : ZenkaiColors.textPrimary;
        fg = ZenkaiColors.textOnLightCta;
        border = null;
      case ZenkaiButtonVariant.accent:
        bg = !enabled
            ? ZenkaiColors.accentPrimary.withValues(alpha: 0.4)
            : _hovered
                ? ZenkaiColors.accentHover
                : ZenkaiColors.accentPrimary;
        fg = ZenkaiColors.textOnAccent;
        border = null;
      case ZenkaiButtonVariant.secondary:
        bg = _hovered ? const Color(0xFF232834) : ZenkaiColors.surfaceElevated;
        fg = ZenkaiColors.textPrimary;
        border = Border.all(color: _hovered ? ZenkaiColors.borderStrong : ZenkaiColors.borderDefault);
      case ZenkaiButtonVariant.ghost:
        bg = _hovered ? ZenkaiColors.surfaceHover : Colors.transparent;
        fg = _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary;
        border = null;
      case ZenkaiButtonVariant.destructive:
        bg = _hovered ? const Color(0x33E55353) : ZenkaiColors.errorBg;
        fg = ZenkaiColors.accentText;
        border = Border.all(color: const Color(0x59E55353));
      case ZenkaiButtonVariant.icon:
        bg = _hovered
            ? const Color(0xFF252B38)
            : ZenkaiColors.surfaceElevated.withValues(alpha: 0.78);
        fg = widget.active ? ZenkaiColors.accentText : ZenkaiColors.textPrimary;
        border = Border.all(color: _hovered ? ZenkaiColors.borderStrong : ZenkaiColors.borderDefault);
    }

    final radius = v == ZenkaiButtonVariant.ghost ? ZenkaiRadii.sm : ZenkaiRadii.md;
    final isIcon = v == ZenkaiButtonVariant.icon || widget.label.isEmpty;

    Widget content = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.leading != null) widget.leading!,
        if (widget.icon != null) Icon(widget.icon, size: 17, color: fg),
        if (!isIcon) ...[
          if (widget.icon != null || widget.leading != null) const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: ZText.sans,
                fontSize: 14,
                fontWeight: v == ZenkaiButtonVariant.ghost ? FontWeight.w500 : FontWeight.w600,
                color: fg,
                height: 1.2,
              ),
            ),
          ),
        ],
      ],
    );

    Widget button = AnimatedScale(
      scale: _pressed ? 0.98 : 1.0,
      duration: const Duration(milliseconds: 80),
      curve: Curves.easeOut,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Material(
          color: bg,
          shape: v == ZenkaiButtonVariant.icon && isIcon && widget.label.isEmpty
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: border?.top ?? BorderSide.none)
              : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: border?.top ?? BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onPressed,
            onHover: (h) => setState(() => _hovered = h),
            onHighlightChanged: _setPressed,
            hoverColor: Colors.transparent,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Container(
              height: widget.height,
              width: isIcon ? widget.height : null,
              padding: widget.padding ??
                  (isIcon ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16)),
              alignment: Alignment.center,
              child: content,
            ),
          ),
        ),
      ),
    );

    if (widget.expanded) {
      button = SizedBox(width: double.infinity, child: button);
    }
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

// ---------------------------------------------------------------------------
// Chips
// ---------------------------------------------------------------------------

class ZenkaiChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final double height;
  final IconData? icon;
  final String? trailing;

  const ZenkaiChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.height = 32,
    this.icon,
    this.trailing,
  });

  @override
  State<ZenkaiChip> createState() => _ZenkaiChipState();
}

class _ZenkaiChipState extends State<ZenkaiChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final bg = selected
        ? ZenkaiColors.accentSubtle
        : _hovered
            ? const Color(0xFF1F2430)
            : ZenkaiColors.surfaceElevated;
    final borderColor = selected
        ? ZenkaiColors.accentBorder
        : _hovered
            ? ZenkaiColors.borderDefault
            : ZenkaiColors.borderSubtle;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 14, color: selected ? ZenkaiColors.accentText : ZenkaiColors.textSecondary),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontFamily: ZText.sans,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: selected || _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 6),
                Text(
                  widget.trailing!,
                  style: ZText.monoStyle.copyWith(
                    fontSize: 11,
                    color: selected ? ZenkaiColors.accentText : ZenkaiColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// State panel (empty / error / offline / no account)
// ---------------------------------------------------------------------------

class ZenkaiStatePanel extends StatelessWidget {
  final IconData? icon;
  final Widget? iconWidget;
  final String title;
  final String description;
  final bool isError;
  final List<Widget> actions;
  final bool card;
  const ZenkaiStatePanel({
    super.key,
    this.icon,
    this.iconWidget,
    required this.title,
    required this.description,
    this.isError = false,
    this.actions = const [],
    this.card = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isError ? ZenkaiColors.errorBg : ZenkaiColors.surfaceCard,
                borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
                border: Border.all(
                  color: isError ? const Color(0x59E55353) : ZenkaiColors.borderDefault,
                ),
              ),
              alignment: Alignment.center,
              child: iconWidget ??
                  Icon(
                    icon ?? Icons.movie_filter_outlined,
                    size: 24,
                    color: isError ? ZenkaiColors.error : ZenkaiColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: ZText.h3()),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: ZText.sans,
                fontSize: 13.5,
                height: 1.55,
                color: ZenkaiColors.textSecondary,
              ),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );

    if (!card) return Center(child: content);
    return Container(
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceCard,
        borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
        border: Border.all(color: ZenkaiColors.borderSubtle),
      ),
      child: Center(child: content),
    );
  }
}

// ---------------------------------------------------------------------------
// Skeletons
// ---------------------------------------------------------------------------

class SkeletonBox extends StatefulWidget {
  final double? width;
  final double? height;
  final double radius;
  final BoxConstraints? constraints;
  const SkeletonBox({super.key, this.width, this.height, this.radius = ZenkaiRadii.md, this.constraints});

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final staticMode = MediaQuery.disableAnimationsOf(context);
    Widget buildBox() => Container(
          width: widget.width,
          height: widget.height,
          constraints: widget.constraints,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: staticMode
                ? null
                : LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: const [Color(0xFF14171E), Color(0xFF1D222D), Color(0xFF14171E)],
                    stops: const [0.1, 0.5, 0.9],
                    transform: _SlidingGradientTransform(_controller.value * 2 - 1),
                  ),
            color: staticMode ? const Color(0xFF171B24) : null,
          ),
        );
    if (staticMode) return buildBox();
    return AnimatedBuilder(animation: _controller, builder: (_, __) => buildBox());
  }
}

class _SlidingGradientTransform extends GradientTransform {
  final double slide;
  const _SlidingGradientTransform(this.slide);
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * slide, 0, 0);
  }
}

class PosterSkeleton extends StatelessWidget {
  final double width;
  const PosterSkeleton({super.key, this.width = 176});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 2 / 3, child: SkeletonBox(width: width)),
          const SizedBox(height: 8),
          SkeletonBox(width: width * 0.82, height: 14, radius: 4),
          const SizedBox(height: 6),
          SkeletonBox(width: width * 0.54, height: 11, radius: 4),
        ],
      ),
    );
  }
}

/// Responsive poster grid that matches the design breakpoints.
class ResponsivePosterGrid extends StatelessWidget {
  final List<Widget> children;
  final bool compact;
  const ResponsivePosterGrid({super.key, required this.children, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      int cols;
      double gapX;
      double gapY;
      if (w < 600) {
        cols = 3;
        gapX = 10;
        gapY = 16;
      } else if (w < 900) {
        cols = 4;
        gapX = 16;
        gapY = 22;
      } else if (w < 1440) {
        cols = 5;
        gapX = 20;
        gapY = 26;
      } else {
        cols = 6;
        gapX = 20;
        gapY = 26;
      }
      return Column(
        children: [
          for (var i = 0; i < children.length; i += cols) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var c = 0; c < cols; c++) ...[
                  Expanded(
                    child: i + c < children.length ? children[i + c] : const SizedBox.shrink(),
                  ),
                  if (c < cols - 1) SizedBox(width: gapX),
                ],
              ],
            ),
            if (i + cols < children.length) SizedBox(height: gapY),
          ],
        ],
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Search field
// ---------------------------------------------------------------------------

class ZenkaiSearchField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool showShortcut;
  final double height;

  const ZenkaiSearchField({
    super.key,
    required this.controller,
    this.hint = 'Search anime by title, studio, or genre...',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.focusNode,
    this.autofocus = false,
    this.showShortcut = false,
    this.height = 42,
  });

  @override
  State<ZenkaiSearchField> createState() => _ZenkaiSearchFieldState();
}

class _ZenkaiSearchFieldState extends State<ZenkaiSearchField> {
  late FocusNode _focusNode;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocus);
    widget.controller.addListener(_onTextChanged);
  }

  void _onFocus() => setState(() => _focused = _focusNode.hasFocus);
  void _onTextChanged() => setState(() {});

  @override
  void dispose() {
    _focusNode.removeListener(_onFocus);
    widget.controller.removeListener(_onTextChanged);
    if (widget.focusNode == null) _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasText = widget.controller.text.isNotEmpty;
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceElevated,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: _focused ? ZenkaiColors.borderStrong : ZenkaiColors.borderDefault),
        boxShadow: _focused
            ? const [BoxShadow(color: ZenkaiColors.accentSubtle, blurRadius: 0, spreadRadius: 2)]
            : null,
      ),
      child: Row(
        children: [
          const SizedBox(width: 12),
          const Icon(Icons.search, size: 17, color: ZenkaiColors.textTertiary),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              cursorColor: ZenkaiColors.accentPrimary,
              style: const TextStyle(
                fontFamily: ZText.sans,
                fontSize: 14,
                color: ZenkaiColors.textPrimary,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: const TextStyle(
                  fontFamily: ZText.sans,
                  fontSize: 14,
                  color: ZenkaiColors.textTertiary,
                ),
              ),
            ),
          ),
          if (hasText)
            InkWell(
              onTap: () {
                widget.controller.clear();
                widget.onChanged?.call('');
                widget.onClear?.call();
              },
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.close, size: 16, color: ZenkaiColors.textSecondary),
              ),
            )
          else if (widget.showShortcut)
            Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: ZenkaiColors.surfaceCard,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: ZenkaiColors.borderSubtle),
              ),
              child: Text('Ctrl+K', style: ZText.monoStyle.copyWith(fontSize: 10.5, color: ZenkaiColors.textTertiary)),
            ),
          if (hasText) const SizedBox(width: 6),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Artwork
// ---------------------------------------------------------------------------

class MissingArtwork extends StatelessWidget {
  final String? label;
  final double markSize;
  const MissingArtwork({super.key, this.label = 'Artwork unavailable', this.markSize = 36});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF161A24), Color(0xFF0E1016)],
        ),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Opacity(opacity: 0.22, child: ZenkaiMark(size: markSize)),
          if (label != null) ...[
            const SizedBox(height: 8),
            Text(
              label!,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: ZText.sans,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: ZenkaiColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Network image with memory-aware decoding and graceful missing-art fallback.
class ZenkaiImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final int? cacheWidth;
  final String? fallbackLabel;
  final double fallbackMarkSize;
  const ZenkaiImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.fallbackLabel,
    this.fallbackMarkSize = 36,
  });

  @override
  Widget build(BuildContext context) {
    final u = url;
    if (u == null || u.isEmpty) {
      return MissingArtwork(label: fallbackLabel, markSize: fallbackMarkSize);
    }
    if (u.startsWith('assets/')) {
      return Image.asset(u, fit: fit, errorBuilder: (_, __, ___) => MissingArtwork(label: fallbackLabel));
    }
    return CachedNetworkImage(
      imageUrl: u,
      fit: fit,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder: (_, __) => Container(color: ZenkaiColors.surfaceCard),
      errorWidget: (_, __, ___) => MissingArtwork(label: fallbackLabel, markSize: fallbackMarkSize),
    );
  }
}

/// Scrollable body for bottom sheets and dialogs. Limits the height so long
/// content (subtitle tracks, filters, sources) scrolls instead of overflowing,
/// including in Android landscape.
class ZenkaiSheetScroll extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double maxHeightFraction;
  const ZenkaiSheetScroll({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.maxHeightFraction = 0.88,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * maxHeightFraction),
      child: SingleChildScrollView(
        padding: padding,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Toast
// ---------------------------------------------------------------------------

enum ToastType { success, error, info }

class ZenkaiToast {
  static void show(
    BuildContext context,
    String message, {
    ToastType type = ToastType.success,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 3600),
  }) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _ToastWidget(
        message: message,
        type: type,
        actionLabel: actionLabel,
        onAction: onAction == null
            ? null
            : () {
                onAction();
                entry.remove();
              },
        duration: duration,
        onDismiss: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }
}

class _ToastWidget extends StatefulWidget {
  final String message;
  final ToastType type;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onDismiss;

  const _ToastWidget({
    required this.message,
    required this.type,
    this.actionLabel,
    this.onAction,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(widget.duration, widget.onDismiss);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = isCompact(context);
    final stripe = switch (widget.type) {
      ToastType.success => ZenkaiColors.success,
      ToastType.error => ZenkaiColors.error,
      ToastType.info => ZenkaiColors.info,
    };
    final content = MouseRegion(
      onEnter: (_) {
        _timer?.cancel();
      },
      onExit: (_) {
        _startTimer();
      },
      child: Container(
        constraints: const BoxConstraints(minWidth: 260, maxWidth: 400),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: ZenkaiColors.surfaceModal,
          borderRadius: BorderRadius.circular(ZenkaiRadii.md),
          border: Border.all(color: ZenkaiColors.borderDefault),
          boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 3, height: 18, decoration: BoxDecoration(color: stripe, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                widget.message,
                style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textPrimary, height: 1.35),
              ),
            ),
            if (widget.actionLabel != null && widget.onAction != null) ...[
              const SizedBox(width: 14),
              GestureDetector(
                onTap: widget.onAction,
                child: Text(
                  widget.actionLabel!,
                  style: const TextStyle(
                    fontFamily: ZText.sans,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ZenkaiColors.accentText,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    return Positioned(
      left: compact ? 14 : null,
      right: compact ? 14 : 24,
      bottom: compact ? 76 : 24,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutQuart);
            return Opacity(
              opacity: curved.value,
              child: Transform.translate(offset: Offset(0, 14 * (1 - curved.value)), child: child),
            );
          },
          child: Material(color: Colors.transparent, child: content),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Misc
// ---------------------------------------------------------------------------

/// Small monospace badge (e.g. `EP 04`).
class MonoBadge extends StatelessWidget {
  final String text;
  final Color? color;
  final Color? background;
  const MonoBadge(this.text, {super.key, this.color, this.background});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background ?? const Color(0xD60B0C0F),
        borderRadius: BorderRadius.circular(ZenkaiRadii.xs),
        border: Border.all(color: ZenkaiColors.borderSubtle),
      ),
      child: Text(
        text,
        style: ZText.monoStyle.copyWith(fontSize: 11, color: color ?? ZenkaiColors.textPrimary),
      ),
    );
  }
}

/// Thin progress bar used on cards and panels.
class ZenkaiProgressBar extends StatelessWidget {
  final double value;
  final double height;
  const ZenkaiProgressBar({super.key, required this.value, this.height = 3});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(color: const Color(0x2EFFFFFF)),
            FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutQuart,
                color: ZenkaiColors.accentPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Copies text and confirms with a toast.
Future<void> copyText(BuildContext context, String text, {String? label}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    ZenkaiToast.show(context, label ?? 'Copied to clipboard');
  }
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

String formatBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  double v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
}

String formatEpisodeNumber(int n) => n.toString().padLeft(2, '0');

String timeAgo(int timestampMs) {
  final diff = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(timestampMs));
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}
